import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../../core/api/exceptions.dart';
import '../../../l10n/l10n.dart';
import '../data/preview_api_client.dart';
import '../domain/preview_models.dart';
import '../domain/preview_paths.dart';

const int defaultPreviewChunkSize = 1024 * 1024;
const int previewHardLoadedBytesCap = 20 * 1024 * 1024;

class PreviewErrorInfo {
  const PreviewErrorInfo({
    required this.message,
    this.code,
    this.apiCode,
    this.httpStatus,
    this.reason,
    this.retryable = true,
  });

  final String message;

  /// 客户端归一化错误码（如 `preview_forbidden` / `preview_not_found`）。
  final String? code;
  final int? apiCode;
  final int? httpStatus;
  final String? reason;
  final bool retryable;

  @override
  String toString() =>
      'PreviewErrorInfo(code: $code, apiCode: $apiCode, message: $message)';
}

/// 将任意预览异常映射为可展示的中文错误信息与稳定错误码。
PreviewErrorInfo mapPreviewError(Object error) {
  if (error is GatewayApiException) {
    final status = error.httpStatus;
    final code = error.code;
    final reason = error.reason;
    if (status == 403 ||
        code == 42007 ||
        reason == 'PATH_FORBIDDEN_BY_POLICY' ||
        reason == 'PATH_FORBIDDEN') {
      return PreviewErrorInfo(
        message: L10n.current.prevErrorForbidden,
        code: 'preview_forbidden',
        apiCode: code,
        httpStatus: status,
        reason: reason,
        retryable: true,
      );
    }
    if (status == 404 ||
        code == 40404 ||
        code == 40409 ||
        reason == 'FS_PATH_NOT_FOUND' ||
        reason == 'FILE_NOT_FOUND') {
      return PreviewErrorInfo(
        message: L10n.current.prevErrorNotFound,
        code: 'preview_not_found',
        apiCode: code,
        httpStatus: status,
        reason: reason,
        retryable: true,
      );
    }
    final msg = error.msg.trim();
    final transient = error.isTransientNetworkFailure;
    return PreviewErrorInfo(
      message: msg.isNotEmpty
          ? msg
          : transient
          ? L10n.current.prevErrorNetwork
          : L10n.current.prevErrorLoadFailedCode('$code'),
      code: transient ? 'preview_network' : 'preview_api_error',
      apiCode: code,
      httpStatus: status,
      reason: reason,
      retryable: true,
    );
  }
  if (error is PreviewStreamException) {
    if (error.isTicketExpired) {
      return PreviewErrorInfo(
        message: L10n.current.prevErrorTicketExpired,
        code: 'preview_ticket_expired',
        httpStatus: 401,
        reason: error.reason,
        retryable: true,
      );
    }
    if (error.statusCode == 416) {
      return PreviewErrorInfo(
        message: L10n.current.prevErrorRangeInvalid,
        code: 'preview_range_invalid',
        httpStatus: 416,
        reason: error.reason,
        retryable: true,
      );
    }
    return PreviewErrorInfo(
      message: error.message.trim().isNotEmpty
          ? error.message
          : L10n.current.prevErrorLoadFileFailed('${error.statusCode}'),
      code: 'preview_stream_error',
      httpStatus: error.statusCode == 0 ? null : error.statusCode,
      reason: error.reason,
      retryable: true,
    );
  }
  if (error is PreviewUrlSecurityException) {
    return PreviewErrorInfo(
      message: L10n.current.prevErrorUnsafeUrl,
      code: 'preview_url_rejected',
      retryable: false,
    );
  }
  if (error is PreviewFormatException) {
    return PreviewErrorInfo(
      message: error.message,
      code: 'preview_format_error',
      retryable: true,
    );
  }
  final text = error.toString().replaceFirst('Exception: ', '').trim();
  return PreviewErrorInfo(
    message: text.isEmpty ? L10n.current.prevErrorLoadPreview : text,
    code: 'preview_unknown_error',
    retryable: true,
  );
}

enum PreviewMarkdownMode { rendered, source }

/// 每个打开文件各自的视图状态（切 Tab 再切回来不丢模式/滚动/已加载内容）。
class PreviewViewState {
  PreviewMarkdownMode markdownMode = PreviewMarkdownMode.rendered;
  bool wordWrap = true;
  bool highlightEnabled = true;
  bool highlightConfigured = false;
  int maxLineChars = 2000;

  String text = '';
  Uint8List rawBytes = Uint8List(0);
  int loadedBytes = 0;
  int? totalSize;
  int? loadedBytesCap;
  bool truncatedByCap = false;
  bool isLoadingContent = false;
  bool contentLoaded = false;
  bool isLoadingMore = false;
  String? loadMoreError;

  double scrollOffset = 0;
  int? pendingJumpLine;
  int? highlightedLine;
  final Set<int> expandedLongLines = <int>{};

  Uint8List? imageBytes;
  bool isLoadingImage = false;
  String? imageError;
  int? imageWidth;
  int? imageHeight;
  String? imageMime;
  String? imageEtag;
  String? loadedImageUrl;

  bool get canLoadMore {
    if (!truncatedByCap) return false;
    final total = totalSize;
    if (total == null || total <= 0) return false;
    if (loadedBytes >= total) return false;
    if (loadedBytes >= previewHardLoadedBytesCap) return false;
    return true;
  }

  bool get isEmptyText => contentLoaded && rawBytes.isEmpty && text.isEmpty;
}

class PreviewTab {
  PreviewTab({required this.id, required this.target});

  final String id;
  PreviewTargetModel target;
  PreviewManifestModel? manifest;
  bool isLoadingManifest = false;
  PreviewErrorInfo? error;
  int generation = 0;
  int lastUsedTick = 0;
  Future<void>? inFlight;
  Future<void>? contentInFlight;
  final PreviewViewState viewState = PreviewViewState();

  String displayNameFor(AppLocalizations l10n) =>
      previewFileNameForTarget(target, fallback: l10n.prevUntitledFile);

  String get displayName => displayNameFor(L10n.current);
}

class _StalePreviewLoad implements Exception {
  const _StalePreviewLoad();
}

/// 引用资料预览会话控制器：管理多 Tab、manifest 加载、分块 Range 拉取、
/// 票据过期自动重签一次重试、竞态防护与每个 Tab 独立的视图状态。
class PreviewSessionController extends ChangeNotifier {
  PreviewSessionController({
    required PreviewTargetModel initialTarget,
    required this.api,
    this.previewBaseUrl = '',
    this.maxTabs = 10,
  }) : _initialTarget = initialTarget {
    final tab = _createTab(initialTarget);
    tab.lastUsedTick = ++_useTick;
    _tabs.add(tab);
    _activeIndex = 0;
  }

  final PreviewApiClient api;
  final PreviewTargetModel _initialTarget;

  /// 当前 Host 的预览服务 baseUrl（用于外部/下载 URL 的上下文记录）。
  final String previewBaseUrl;
  final int maxTabs;

  final List<PreviewTab> _tabs = <PreviewTab>[];
  final Map<String, Future<Uint8List>> _markdownImageFutures =
      <String, Future<Uint8List>>{};

  int _activeIndex = 0;
  int _nextTabId = 0;
  int _useTick = 0;
  bool _disposed = false;

  PreviewTargetModel get initialTarget => _initialTarget;

  List<PreviewTab> get tabs => List<PreviewTab>.unmodifiable(_tabs);

  int get activeTabIndex => _tabs.isEmpty ? 0 : _activeIndex;

  PreviewTab? get activeTab =>
      _tabs.isEmpty ? null : _tabs[_activeIndex.clamp(0, _tabs.length - 1)];

  PreviewTargetModel? get activeTarget => activeTab?.target;

  PreviewManifestModel? get manifest => activeTab?.manifest;

  bool get isLoadingManifest => activeTab?.isLoadingManifest ?? false;

  PreviewErrorInfo? get error => activeTab?.error;

  PreviewViewState? get viewState => activeTab?.viewState;

  bool get isDisposed => _disposed;

  bool get hasOpenTabs => _tabs.isNotEmpty;

  PreviewTab _createTab(PreviewTargetModel target) {
    return PreviewTab(id: '${target.tabKey}#${_nextTabId++}', target: target);
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  bool _isStale(PreviewTab tab, int generation) {
    if (_disposed) return true;
    if (tab.generation != generation) return true;
    return !_tabs.contains(tab);
  }

  bool _contentReady(PreviewTab tab) {
    final manifest = tab.manifest;
    if (manifest == null) return false;
    if (manifest.hasConversionInProgress) return true;
    if (manifest.shouldShowUnsupportedCard) return true;
    if (!manifest.isBuiltinRenderer) return true;
    final vs = tab.viewState;
    switch (manifest.kind) {
      case PreviewKind.markdown:
      case PreviewKind.source:
        return vs.contentLoaded;
      case PreviewKind.image:
        return vs.imageBytes != null && vs.imageError == null;
      default:
        return true;
    }
  }

  /// 加载当前激活 Tab；`forceReload` 时带 ETag 刷新。
  ///
  /// 同一 Tab 的在途请求会被合并，连续点击重试不会叠加网络请求。
  Future<void> load({bool forceReload = false}) {
    final tab = activeTab;
    if (tab == null || _disposed) return Future<void>.value();
    if (tab.inFlight != null) return tab.inFlight!;
    if (!forceReload &&
        tab.manifest != null &&
        tab.error == null &&
        _contentReady(tab)) {
      return Future<void>.value();
    }
    return _loadTab(tab, forceReload: forceReload);
  }

  Future<void> _loadTab(PreviewTab tab, {required bool forceReload}) {
    if (tab.inFlight != null) return tab.inFlight!;
    final future = _doLoadTab(tab, forceReload: forceReload);
    tab.inFlight = future;
    unawaited(
      future.whenComplete(() {
        if (identical(tab.inFlight, future)) tab.inFlight = null;
      }),
    );
    return future;
  }

  Future<void> _doLoadTab(PreviewTab tab, {required bool forceReload}) async {
    final gen = ++tab.generation;
    tab.isLoadingManifest = true;
    tab.error = null;
    final vs = tab.viewState;
    vs.isLoadingMore = false;
    vs.loadMoreError = null;
    _notify();
    try {
      final manifest = await api.createManifest(tab.target);
      if (_isStale(tab, gen)) return;
      tab.manifest = manifest;
      tab.isLoadingManifest = false;
      _applyManifestDefaults(tab, manifest);
      _notify();
      await _loadContentForManifest(
        tab,
        manifest,
        gen,
        forceReload: forceReload,
      );
    } on _StalePreviewLoad {
      return;
    } catch (error) {
      if (_isStale(tab, gen)) return;
      tab.isLoadingManifest = false;
      tab.viewState.isLoadingContent = false;
      tab.viewState.isLoadingImage = false;
      tab.error = mapPreviewError(error);
      _notify();
    }
  }

  void _applyManifestDefaults(PreviewTab tab, PreviewManifestModel manifest) {
    final vs = tab.viewState;
    final limits = manifest.limits;
    if (limits != null) {
      vs.truncatedByCap = limits.truncatedByCap;
      if (limits.totalBytes != null) vs.totalSize = limits.totalBytes;
      if (limits.loadedBytesCap != null) {
        vs.loadedBytesCap = limits.loadedBytesCap;
      }
      vs.maxLineChars = limits.maxLineChars;
      if (!vs.highlightConfigured) {
        vs.highlightEnabled = limits.highlightEnabled;
        vs.highlightConfigured = true;
      }
    }
    final artifactTotal = manifest.artifacts.text?.totalBytes ?? manifest.size;
    if (vs.totalSize == null && artifactTotal != null) {
      vs.totalSize = artifactTotal;
    }
    if (!vs.contentLoaded) {
      if (manifest.kind == PreviewKind.markdown && tab.target.line != null) {
        vs.markdownMode = PreviewMarkdownMode.source;
        vs.pendingJumpLine = tab.target.line;
      } else if (manifest.kind == PreviewKind.source &&
          tab.target.line != null) {
        vs.pendingJumpLine = tab.target.line;
      }
    }
  }

  Future<void> _loadContentForManifest(
    PreviewTab tab,
    PreviewManifestModel manifest,
    int gen, {
    required bool forceReload,
  }) async {
    if (manifest.hasConversionInProgress) return;
    if (manifest.shouldShowUnsupportedCard) return;
    if (!manifest.isBuiltinRenderer) return;
    final vs = tab.viewState;
    switch (manifest.kind) {
      case PreviewKind.markdown:
      case PreviewKind.source:
        await _loadTextInitial(
          tab,
          manifest,
          gen,
          refresh: forceReload && vs.contentLoaded,
        );
      case PreviewKind.image:
        await _loadImage(
          tab,
          manifest,
          gen,
          refresh: forceReload && (vs.imageBytes?.isNotEmpty ?? false),
        );
      default:
        return;
    }
  }

  Future<void> _loadTextInitial(
    PreviewTab tab,
    PreviewManifestModel manifest,
    int gen, {
    required bool refresh,
  }) async {
    final vs = tab.viewState;
    final artifact = manifest.artifacts.text;
    final totalFromManifest =
        manifest.limits?.totalBytes ?? artifact?.totalBytes ?? manifest.size;
    if (totalFromManifest != null) vs.totalSize = totalFromManifest;
    vs.truncatedByCap = manifest.limits?.truncatedByCap ?? vs.truncatedByCap;
    vs.maxLineChars = manifest.maxLineChars;

    if (manifest.size == 0 || totalFromManifest == 0) {
      vs.rawBytes = Uint8List(0);
      vs.text = '';
      vs.loadedBytes = 0;
      vs.isLoadingContent = false;
      vs.contentLoaded = true;
      vs.loadMoreError = null;
      tab.error = null;
      _notify();
      return;
    }
    if (artifact == null || (artifact.url ?? '').isEmpty) {
      vs.isLoadingContent = false;
      tab.error = PreviewErrorInfo(
        message: L10n.current.prevErrorMissingText,
        code: 'preview_missing_artifact',
        retryable: true,
      );
      _notify();
      return;
    }

    final hasExisting = vs.rawBytes.isNotEmpty;
    final ifNoneMatch = refresh && hasExisting
        ? (artifact.etag ?? manifest.etag)
        : null;
    vs.isLoadingContent = true;
    vs.loadMoreError = null;
    _notify();

    try {
      final chunkSize = (artifact.chunkSize ?? defaultPreviewChunkSize) > 0
          ? artifact.chunkSize!
          : defaultPreviewChunkSize;
      final total = vs.totalSize;
      int? start;
      int? end;
      if (total != null && total > 0) {
        var len = chunkSize;
        final cap = manifest.limits?.loadedBytesCap;
        if (cap != null && cap > 0 && cap < len) len = cap;
        if (total < len) len = total;
        if (len < 1) len = 1;
        start = 0;
        end = len - 1;
      }
      final result = await _fetchWithTicketRetry(
        tab,
        manifest,
        (m) => m.artifacts.text?.url ?? '',
        rangeStart: start,
        rangeEnd: end,
        ifNoneMatch: ifNoneMatch,
        isStale: () => _isStale(tab, gen),
      );
      if (_isStale(tab, gen)) return;
      if (result.statusCode == 304) {
        vs.isLoadingContent = false;
        vs.contentLoaded = true;
        tab.error = null;
        if (result.totalSize != null) vs.totalSize = result.totalSize;
        _notify();
        return;
      }
      final bytes = Uint8List.fromList(result.bytes);
      vs.rawBytes = bytes;
      vs.text = utf8.decode(bytes, allowMalformed: true);
      vs.loadedBytes = bytes.length;
      if (result.totalSize != null) vs.totalSize = result.totalSize;
      vs.expandedLongLines.clear();
      vs.contentLoaded = true;
      vs.isLoadingContent = false;
      tab.error = null;
      _notify();
    } on _StalePreviewLoad {
      rethrow;
    } catch (error) {
      if (_isStale(tab, gen)) return;
      vs.isLoadingContent = false;
      tab.error = mapPreviewError(error);
      _notify();
    }
  }

  Future<void> _loadImage(
    PreviewTab tab,
    PreviewManifestModel manifest,
    int gen, {
    required bool refresh,
  }) async {
    final vs = tab.viewState;
    final artifact = manifest.artifacts.primaryImage;
    if (artifact == null || (artifact.url ?? '').isEmpty) {
      vs.isLoadingImage = false;
      vs.imageError = L10n.current.prevErrorMissingImage;
      _notify();
      return;
    }
    final existing = vs.imageBytes;
    final ifNoneMatch = refresh && existing != null && existing.isNotEmpty
        ? (artifact.etag ?? manifest.etag)
        : null;
    vs.isLoadingImage = true;
    vs.imageError = null;
    _notify();
    try {
      final result = await _fetchWithTicketRetry(
        tab,
        manifest,
        (m) =>
            (m.artifacts.imagePreview ?? m.artifacts.imageOriginal)?.url ?? '',
        ifNoneMatch: ifNoneMatch,
        isStale: () => _isStale(tab, gen),
      );
      if (_isStale(tab, gen)) return;
      if (result.statusCode == 304 && existing != null) {
        vs.isLoadingImage = false;
        vs.imageEtag = result.etag ?? artifact.etag ?? manifest.etag;
        _notify();
        return;
      }
      final bytes = Uint8List.fromList(result.bytes);
      vs.imageBytes = bytes;
      vs.loadedImageUrl = artifact.url;
      vs.imageEtag = result.etag ?? artifact.etag ?? manifest.etag;
      vs.imageMime = artifact.mime ?? manifest.mime;
      vs.imageWidth = artifact.width;
      vs.imageHeight = artifact.height;
      vs.isLoadingImage = false;
      vs.imageError = null;
      vs.contentLoaded = true;
      _notify();
    } on _StalePreviewLoad {
      rethrow;
    } catch (error) {
      if (_isStale(tab, gen)) return;
      vs.isLoadingImage = false;
      vs.imageError = mapPreviewError(error).message;
      _notify();
    }
  }

  Future<PreviewBytesResult> _fetchWithTicketRetry(
    PreviewTab tab,
    PreviewManifestModel manifest,
    String Function(PreviewManifestModel manifest) selectUrl, {
    int? rangeStart,
    int? rangeEnd,
    String? ifNoneMatch,
    required bool Function() isStale,
  }) async {
    var current = manifest;
    Future<PreviewBytesResult> attempt() {
      final url = selectUrl(current);
      if (url.trim().isEmpty) {
        throw PreviewFormatException(L10n.current.prevErrorResourceUrlEmpty);
      }
      return api.fetchBytes(
        url,
        rangeStart: rangeStart,
        rangeEnd: rangeEnd,
        ifNoneMatch: ifNoneMatch,
      );
    }

    try {
      return await attempt();
    } on PreviewStreamException catch (error) {
      if (!error.isTicketExpired) rethrow;
      if (isStale()) throw const _StalePreviewLoad();
      final refreshed = await api.createManifest(tab.target);
      if (isStale()) throw const _StalePreviewLoad();
      tab.manifest = refreshed;
      current = refreshed;
      // 只重试一次，防止无限循环；第二次失败直接抛给上层显示错误页。
      return await attempt();
    }
  }

  /// 继续按已加载偏移拉取下一块文本（「加载更多」）。
  Future<void> loadMore() async {
    final tab = activeTab;
    if (tab == null || _disposed) return;
    if (tab.viewState.isLoadingMore) return;
    final manifest = tab.manifest;
    if (manifest == null) return;
    final vs = tab.viewState;
    final total =
        vs.totalSize ??
        manifest.limits?.totalBytes ??
        manifest.artifacts.text?.totalBytes ??
        manifest.size;
    if (total == null || total <= 0) return;
    final start = vs.loadedBytes;
    if (start >= total) return;
    if (start >= previewHardLoadedBytesCap) {
      vs.loadMoreError = L10n.current.prevErrorMaxSize;
      _notify();
      return;
    }
    final gen = tab.generation;
    vs.isLoadingMore = true;
    vs.loadMoreError = null;
    _notify();
    try {
      var chunk = manifest.artifacts.text?.chunkSize ?? defaultPreviewChunkSize;
      if (chunk <= 0) chunk = defaultPreviewChunkSize;
      final hardRemaining = previewHardLoadedBytesCap - start;
      final totalRemaining = total - start;
      var remaining = totalRemaining < hardRemaining
          ? totalRemaining
          : hardRemaining;
      if (remaining <= 0) remaining = 0;
      if (remaining == 0) {
        vs.isLoadingMore = false;
        _notify();
        return;
      }
      final len = chunk < remaining ? chunk : remaining;
      final end = start + len - 1;
      final result = await _fetchWithTicketRetry(
        tab,
        manifest,
        (m) => m.artifacts.text?.url ?? '',
        rangeStart: start,
        rangeEnd: end,
        isStale: () => _isStale(tab, gen),
      );
      if (_isStale(tab, gen)) return;
      if (result.statusCode == 304) {
        vs.isLoadingMore = false;
        _notify();
        return;
      }
      final merged = BytesBuilder(copy: false)
        ..add(vs.rawBytes)
        ..add(result.bytes);
      vs.rawBytes = merged.toBytes();
      vs.text = utf8.decode(vs.rawBytes, allowMalformed: true);
      vs.loadedBytes = vs.rawBytes.length;
      if (result.totalSize != null) vs.totalSize = result.totalSize;
      vs.isLoadingMore = false;
      vs.loadMoreError = null;
      tab.error = null;
      _notify();
    } on _StalePreviewLoad {
      return;
    } catch (error) {
      if (_isStale(tab, gen)) return;
      vs.isLoadingMore = false;
      vs.loadMoreError = mapPreviewError(error).message;
      _notify();
    }
  }

  /// 重试当前 Tab 的内容拉取（保留已加载 Manifest，401 时仍会重签一次）。
  Future<void> retryContent() {
    final tab = activeTab;
    if (tab == null || _disposed) return Future<void>.value();
    final manifest = tab.manifest;
    if (manifest == null) return load(forceReload: true);
    if (tab.contentInFlight != null) return tab.contentInFlight!;
    final future = _doRetryContent(tab, manifest);
    tab.contentInFlight = future;
    unawaited(
      future.whenComplete(() {
        if (identical(tab.contentInFlight, future)) tab.contentInFlight = null;
      }),
    );
    return future;
  }

  Future<void> _doRetryContent(
    PreviewTab tab,
    PreviewManifestModel manifest,
  ) async {
    final gen = ++tab.generation;
    tab.error = null;
    final vs = tab.viewState;
    vs.imageError = null;
    vs.loadMoreError = null;
    _notify();
    try {
      if (manifest.hasConversionInProgress) return;
      if (manifest.shouldShowUnsupportedCard) return;
      if (!manifest.isBuiltinRenderer) return;
      if (manifest.kind == PreviewKind.markdown ||
          manifest.kind == PreviewKind.source) {
        final hasExisting = vs.rawBytes.isNotEmpty && vs.contentLoaded;
        await _loadTextInitial(tab, manifest, gen, refresh: hasExisting);
      } else if (manifest.kind == PreviewKind.image) {
        await _loadImage(tab, manifest, gen, refresh: false);
      }
    } on _StalePreviewLoad {
      return;
    } catch (error) {
      if (_isStale(tab, gen)) return;
      tab.error = mapPreviewError(error);
      _notify();
    }
  }

  /// 刷新当前 Tab（manifest + 内容，带 ETag 校验）。
  Future<void> refresh() => load(forceReload: true);

  /// 手动重试当前 Tab 的失败状态。
  Future<void> retry() => load(forceReload: true);

  /// 预留的转换状态轮询接口：调用方或「刷新状态」按钮触发一次清单刷新。
  Future<void> pollConversion() => load(forceReload: true);

  /// 下载当前 Manifest 的 `artifacts.download` 完整字节。
  Future<Uint8List> downloadCurrentFile() async {
    final tab = activeTab;
    if (tab == null || _disposed) {
      throw PreviewFormatException(L10n.current.prevErrorNothingToDownload);
    }
    final manifest = tab.manifest;
    if (manifest == null) {
      throw PreviewFormatException(L10n.current.prevErrorNothingToDownload);
    }
    final url = manifest.artifacts.download?.url;
    if (url == null || url.trim().isEmpty) {
      throw PreviewFormatException(L10n.current.prevErrorNoDownloadResource);
    }
    final gen = tab.generation;
    final result = await _fetchWithTicketRetry(
      tab,
      manifest,
      (m) => m.artifacts.download?.url ?? '',
      isStale: () => _isStale(tab, gen),
    );
    return result.bytes;
  }

  /// 解析并加载 Markdown 相对图片：以主文件目录为基准拼路径，
  /// 调 `createManifest(kind: image)` 获取带票 URL 后拉取字节，带缓存。
  Future<Uint8List> loadMarkdownImage(
    PreviewTargetModel baseTarget,
    String rawUrl,
  ) {
    final key = '${baseTarget.tabKey}|$rawUrl';
    final existing = _markdownImageFutures[key];
    if (existing != null) return existing;
    late Future<Uint8List> tracked;
    tracked = _doLoadMarkdownImage(baseTarget, rawUrl).then<Uint8List>(
      (bytes) => bytes,
      onError: (Object error, StackTrace stack) {
        if (identical(_markdownImageFutures[key], tracked)) {
          _markdownImageFutures.remove(key);
        }
        Error.throwWithStackTrace(error, stack);
      },
    );
    _markdownImageFutures[key] = tracked;
    return tracked;
  }

  Future<Uint8List> _doLoadMarkdownImage(
    PreviewTargetModel baseTarget,
    String rawUrl,
  ) async {
    final imageTarget = relativeMarkdownImageTarget(baseTarget, rawUrl);
    Future<PreviewManifestModel> requestManifest() =>
        api.createManifest(imageTarget);

    var manifest = await requestManifest();
    if (manifest.shouldShowUnsupportedCard) {
      throw PreviewFormatException(L10n.current.prevErrorImageUnsupported);
    }
    var artifact = manifest.artifacts.primaryImage;
    if (artifact == null || (artifact.url ?? '').trim().isEmpty) {
      throw PreviewFormatException(L10n.current.prevErrorMissingImage);
    }
    try {
      final result = await api.fetchBytes(artifact.url!);
      return result.bytes;
    } on PreviewStreamException catch (error) {
      if (!error.isTicketExpired) rethrow;
      manifest = await requestManifest();
      artifact = manifest.artifacts.primaryImage;
      if (artifact == null || (artifact.url ?? '').trim().isEmpty) {
        throw PreviewFormatException(L10n.current.prevErrorMissingImage);
      }
      final result = await api.fetchBytes(artifact.url!);
      return result.bytes;
    }
  }

  void invalidateMarkdownImage(PreviewTargetModel baseTarget, String rawUrl) {
    _markdownImageFutures.remove('${baseTarget.tabKey}|$rawUrl');
  }

  Future<void> openTarget(
    PreviewTargetModel target, {
    bool activate = true,
    bool autoLoad = true,
  }) {
    if (_disposed) return Future<void>.value();
    final key = target.tabKey;
    final existingIndex = _tabs.indexWhere((tab) => tab.target.tabKey == key);
    if (existingIndex >= 0) {
      final tab = _tabs[existingIndex];
      final lineChanged = target.line != tab.target.line;
      tab.target = target;
      if (target.line != null && lineChanged) {
        tab.viewState.pendingJumpLine = target.line;
        if (tab.manifest?.kind == PreviewKind.markdown) {
          tab.viewState.markdownMode = PreviewMarkdownMode.source;
        }
      }
      if (activate) _activeIndex = existingIndex;
      tab.lastUsedTick = ++_useTick;
      _notify();
      if (autoLoad &&
          tab.manifest == null &&
          tab.error == null &&
          tab.inFlight == null) {
        return _loadTab(tab, forceReload: false);
      }
      return Future<void>.value();
    }
    final tab = _createTab(target);
    _tabs.add(tab);
    tab.lastUsedTick = ++_useTick;
    if (activate) _activeIndex = _tabs.length - 1;
    _enforceMaxTabs(keep: tab);
    if (activate) {
      final index = _tabs.indexOf(tab);
      if (index >= 0) _activeIndex = index;
    }
    _notify();
    if (autoLoad) return _loadTab(tab, forceReload: false);
    return Future<void>.value();
  }

  Future<void> openTargets(
    List<PreviewTargetModel> targets, {
    int activeIndex = 0,
    bool autoLoad = true,
  }) async {
    if (targets.isEmpty || _disposed) return;
    final futures = <Future<void>>[];
    for (final target in targets) {
      futures.add(openTarget(target, activate: false, autoLoad: autoLoad));
    }
    final desired = targets[activeIndex.clamp(0, targets.length - 1)];
    final found = _tabs.indexWhere(
      (tab) => tab.target.tabKey == desired.tabKey,
    );
    _activeIndex = found >= 0 ? found : _tabs.length - 1;
    _notify();
    await Future.wait(futures);
  }

  void _enforceMaxTabs({required PreviewTab keep}) {
    final limit = maxTabs < 1 ? 1 : maxTabs;
    while (_tabs.length > limit) {
      var victimIndex = -1;
      var oldestTick = 1 << 62;
      for (var i = 0; i < _tabs.length; i++) {
        final tab = _tabs[i];
        if (identical(tab, keep)) continue;
        if (tab.lastUsedTick < oldestTick) {
          oldestTick = tab.lastUsedTick;
          victimIndex = i;
        }
      }
      if (victimIndex < 0) break;
      final victim = _tabs.removeAt(victimIndex);
      victim.generation++;
      if (victimIndex < _activeIndex) _activeIndex--;
      if (_activeIndex >= _tabs.length && _tabs.isNotEmpty) {
        _activeIndex = _tabs.length - 1;
      }
    }
  }

  void activateTab(int index) {
    if (_disposed || index < 0 || index >= _tabs.length) return;
    if (_activeIndex == index) {
      _tabs[index].lastUsedTick = ++_useTick;
      return;
    }
    _activeIndex = index;
    _tabs[index].lastUsedTick = ++_useTick;
    _notify();
  }

  void closeTab(int index) {
    if (_disposed || index < 0 || index >= _tabs.length) return;
    final removed = _tabs.removeAt(index);
    removed.generation++;
    if (_tabs.isEmpty) {
      _activeIndex = 0;
    } else if (index < _activeIndex) {
      _activeIndex--;
    } else if (index == _activeIndex && _activeIndex >= _tabs.length) {
      _activeIndex = _tabs.length - 1;
    }
    _notify();
  }

  void closeAllTabs() {
    if (_disposed || _tabs.isEmpty) return;
    for (final tab in _tabs) {
      tab.generation++;
    }
    _tabs.clear();
    _activeIndex = 0;
    _notify();
  }

  void setMarkdownMode(PreviewMarkdownMode mode) {
    final tab = activeTab;
    if (tab == null) return;
    if (tab.viewState.markdownMode == mode) return;
    tab.viewState.markdownMode = mode;
    _notify();
  }

  void switchMarkdownMode(PreviewMarkdownMode mode) => setMarkdownMode(mode);

  void setWordWrap(bool enabled) {
    final tab = activeTab;
    if (tab == null) return;
    if (tab.viewState.wordWrap == enabled) return;
    tab.viewState.wordWrap = enabled;
    _notify();
  }

  void toggleWordWrap() {
    final tab = activeTab;
    if (tab == null) return;
    setWordWrap(!tab.viewState.wordWrap);
  }

  void setHighlightEnabled(bool enabled) {
    final tab = activeTab;
    if (tab == null) return;
    if (tab.viewState.highlightEnabled == enabled) return;
    tab.viewState.highlightEnabled = enabled;
    _notify();
  }

  void toggleHighlight() {
    final tab = activeTab;
    if (tab == null) return;
    if (tab.manifest?.limits?.highlightEnabled == false) return;
    setHighlightEnabled(!tab.viewState.highlightEnabled);
  }

  void toggleLongLineExpanded(int lineNumber) {
    final tab = activeTab;
    if (tab == null) return;
    final expanded = tab.viewState.expandedLongLines;
    if (!expanded.add(lineNumber)) {
      expanded.remove(lineNumber);
    }
    _notify();
  }

  void setHighlightedLine(int? lineNumber) {
    final tab = activeTab;
    if (tab == null) return;
    if (tab.viewState.highlightedLine == lineNumber) return;
    tab.viewState.highlightedLine = lineNumber;
    _notify();
  }

  int? consumePendingJump() {
    final tab = activeTab;
    if (tab == null) return null;
    final line = tab.viewState.pendingJumpLine;
    tab.viewState.pendingJumpLine = null;
    return line;
  }

  void requestJumpToLine(int lineNumber) {
    final tab = activeTab;
    if (tab == null) return;
    tab.viewState.pendingJumpLine = lineNumber;
    _notify();
  }

  /// 保存滚动位置但不触发重建（避免滚动时高频刷新）。
  void updateScrollOffset(double offset) {
    final tab = activeTab;
    if (tab == null) return;
    tab.viewState.scrollOffset = offset;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final tab in _tabs) {
      tab.generation++;
    }
    _tabs.clear();
    _markdownImageFutures.clear();
    super.dispose();
  }
}
