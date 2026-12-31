import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../core/api/exceptions.dart';
import '../../../core/api/host_api_client.dart';
import '../../../l10n/l10n.dart';
import '../../hosts/state/hosts_providers.dart';
import '../../preview/preview_feature.dart';
import 'chat_image_preview_route.dart';
import 'chat_image_source.dart';

/// 聊天内联图片字节加载器签名（可在测试中注入覆写）。
typedef ChatImageBytesLoader = Future<Uint8List> Function(
  String src, {
  String? sessionId,
  String? workspaceId,
});

/// 聊天图片加载失败（携带是否「不在可访问范围」的友好分类）。
class ChatImageLoadException implements Exception {
  const ChatImageLoadException(this.message, {this.isAccessDenied = false});

  final String message;
  final bool isAccessDenied;

  @override
  String toString() => 'ChatImageLoadException($message)';
}

class ChatImageCache {
  ChatImageCache({int? maxEntries, int? maxTotalBytes})
    : _maxEntries = maxEntries ?? 24,
      _maxTotalBytes = maxTotalBytes ?? (48 * 1024 * 1024);

  static const int defaultMaxTotalBytes = 48 * 1024 * 1024;

  final int _maxEntries;
  final int _maxTotalBytes;
  int _totalBytes = 0;

  int get totalCachedBytes => _totalBytes;

  final Map<String, Uint8List> _completed = <String, Uint8List>{};
  final Map<String, Future<Uint8List>> _inflight =
      <String, Future<Uint8List>>{};

  void evict(String key) {
    final removed = _completed.remove(key);
    if (removed != null) {
      _totalBytes = (_totalBytes - removed.length).clamp(0, _totalBytes);
    }
    _inflight.remove(key);
  }

  Future<Uint8List> fetch(String key, Future<Uint8List> Function() loader) {
    final cached = _completed.remove(key);
    if (cached != null) {
      _completed[key] = cached;
      return Future<Uint8List>.value(cached);
    }
    final pending = _inflight[key];
    if (pending != null) return pending;
    late Future<Uint8List> future;
    future = loader().then<Uint8List>(
      (bytes) {
        if (identical(_inflight[key], future)) _inflight.remove(key);
        evict(key);
        _completed[key] = bytes;
        _totalBytes += bytes.length;
        while (_completed.length > 1 &&
            (_completed.length > _maxEntries || _totalBytes > _maxTotalBytes)) {
          final oldestKey = _completed.keys.first;
          final removed = _completed.remove(oldestKey);
          if (removed != null) {
            _totalBytes = (_totalBytes - removed.length).clamp(0, _totalBytes);
          }
        }
        return bytes;
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_inflight[key], future)) _inflight.remove(key);
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _inflight[key] = future;
    return future;
  }
}

final ChatImageCache _sharedChatImageCache = ChatImageCache();

String _sharedImageCacheKey({
  required String hostKey,
  required ChatImageSource source,
  String? sessionId,
}) {
  return '$hostKey|${sessionId ?? ''}|${source.kind.name}|${source.value}';
}

/// 清除指定来源在共享图片缓存中的条目（仅清理本机缓存，不触碰远端文件）。
void evictSharedChatImageCache({
  required String src,
  String? hostKey,
  String? sessionId,
  String? baseUrl,
}) {
  final source = classifyChatImageSource(src, baseUrl: baseUrl);
  _sharedChatImageCache.evict(
    _sharedImageCacheKey(
      hostKey: hostKey ?? '',
      source: source,
      sessionId: sessionId,
    ),
  );
}

/// 真实聊天图片加载器：按来源分流到 data URL / 同源鉴权接口 / 外部 http /
/// 电脑本地文件预览清单。
class HttpChatImageBytesLoader {
  HttpChatImageBytesLoader({
    required this.hostApiClient,
    required this.baseUrl,
    required this.hostKey,
    ChatImageCache? cache,
    this.previewStreamAdapter,
  }) : _cache = cache ?? ChatImageCache();

  static const int maxImageBytes = 25 * 1024 * 1024;

  static final Dio _remoteDio = Dio(
    BaseOptions(
      responseType: ResponseType.bytes,
      followRedirects: true,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: const <String, dynamic>{'Accept': 'image/*,*/*;q=0.8'},
    ),
  );

  final HostApiClient hostApiClient;
  final String baseUrl;
  final String hostKey;
  final ChatImageCache _cache;
  final HttpClientAdapter? previewStreamAdapter;

  Future<Uint8List> load(String src, {String? sessionId, String? workspaceId}) {
    final source = classifyChatImageSource(src, baseUrl: baseUrl);
    if (source.value.isEmpty) {
      return Future<Uint8List>.error(
        const ChatImageLoadException('empty image source'),
      );
    }
    final key = _sharedImageCacheKey(
      hostKey: hostKey,
      source: source,
      sessionId: sessionId,
    );
    return _cache.fetch(
      key,
      () => _loadSource(source, sessionId: sessionId, workspaceId: workspaceId),
    );
  }

  Future<Uint8List> _loadSource(
    ChatImageSource source, {
    String? sessionId,
    String? workspaceId,
  }) {
    switch (source.kind) {
      case ChatImageSourceKind.data:
        try {
          final bytes = decodeChatDataUrl(source.value);
          if (bytes.isEmpty) {
            throw const ChatImageLoadException('empty image data');
          }
          return Future<Uint8List>.value(bytes);
        } catch (_) {
          return Future<Uint8List>.error(
            const ChatImageLoadException('invalid image data'),
          );
        }
      case ChatImageSourceKind.sameOriginHttp:
        final uri = Uri.tryParse(source.value);
        if (uri == null) {
          return Future<Uint8List>.error(
            const ChatImageLoadException('invalid image url'),
          );
        }
        return _fetchWithHostClient(uri: uri);
      case ChatImageSourceKind.apiPath:
        return _fetchWithHostClient(path: source.value);
      case ChatImageSourceKind.remoteHttp:
        final uri = Uri.tryParse(source.value);
        if (uri == null) {
          return Future<Uint8List>.error(
            const ChatImageLoadException('invalid image url'),
          );
        }
        return _fetchRemote(uri);
      case ChatImageSourceKind.hostPath:
        return _loadHostPath(
          source.value,
          sessionId: sessionId,
          workspaceId: workspaceId,
        );
    }
  }

  Options _sameOriginOptions() {
    return Options(
      responseType: ResponseType.bytes,
      followRedirects: true,
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 10),
      validateStatus: (status) =>
          status != null && status >= 200 && status < 300,
      headers: const <String, dynamic>{'Accept': 'image/*,*/*;q=0.8'},
    );
  }

  Future<Uint8List> _fetchWithHostClient({String? path, Uri? uri}) async {
    Response<dynamic> response;
    try {
      final options = _sameOriginOptions();
      if (uri != null) {
        response = await hostApiClient.rawDio.getUri<dynamic>(
          uri,
          options: options,
        );
      } else {
        response = await hostApiClient.rawDio.get<dynamic>(
          path!,
          options: options,
        );
      }
    } on DioException catch (error) {
      throw _mapSameOriginError(error);
    } on GatewayApiException catch (error) {
      throw _mapGatewayError(error);
    }
    return _extractResponseBytes(response);
  }

  ChatImageLoadException _mapSameOriginError(DioException error) {
    final inner = error.error;
    if (inner is GatewayApiException) return _mapGatewayError(inner);
    final status = error.response?.statusCode;
    return ChatImageLoadException(
      'image request failed${status == null ? '' : ' ($status)'}',
      isAccessDenied: status == 403,
    );
  }

  ChatImageLoadException _mapGatewayError(GatewayApiException error) {
    final status = error.httpStatus;
    final accessDenied = status == 403 || error.code == 42007;
    return ChatImageLoadException(
      'image request failed${status == null ? '' : ' ($status)'}',
      isAccessDenied: accessDenied,
    );
  }

  Future<Uint8List> _fetchRemote(Uri uri) async {
    try {
      final response = await _remoteDio.getUri<dynamic>(
        uri,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 10),
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );
      return _extractResponseBytes(response);
    } on DioException {
      throw const ChatImageLoadException('image download failed');
    }
  }

  Uint8List _extractResponseBytes(Response<dynamic> response) {
    final contentLength = int.tryParse(
      response.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (contentLength != null && contentLength > maxImageBytes) {
      throw const ChatImageLoadException('image too large');
    }
    final data = response.data;
    final Uint8List bytes;
    if (data is Uint8List) {
      bytes = data;
    } else if (data is List<int>) {
      bytes = Uint8List.fromList(data);
    } else if (data is String) {
      bytes = Uint8List.fromList(data.codeUnits);
    } else {
      bytes = Uint8List(0);
    }
    if (bytes.isEmpty) {
      throw const ChatImageLoadException('empty image response');
    }
    if (bytes.length > maxImageBytes) {
      throw const ChatImageLoadException('image too large');
    }
    return bytes;
  }

  Future<Uint8List> _loadHostPath(
    String path, {
    String? sessionId,
    String? workspaceId,
  }) async {
    final sid = (sessionId ?? '').trim();
    final wid = (workspaceId ?? '').trim();
    final PreviewTargetModel target;
    if (sid.isNotEmpty) {
      target = PreviewTargets.forSessionFile(
        sid,
        path,
        kind: PreviewKind.image,
      );
    } else if (wid.isNotEmpty) {
      target = PreviewTargets.forWorkspaceFile(
        wid,
        path,
        kind: PreviewKind.image,
      );
    } else {
      throw const ChatImageLoadException(
        'no session or workspace context',
        isAccessDenied: true,
      );
    }
    final api = HttpPreviewApiClient(
      hostApiClient: hostApiClient,
      baseUrl: baseUrl,
      httpClientAdapter: previewStreamAdapter,
    );
    try {
      var manifest = await api.createManifest(target);
      if (manifest.shouldShowUnsupportedCard) {
        throw const ChatImageLoadException('unsupported image');
      }
      var url = manifest.artifacts.primaryImage?.url?.trim() ?? '';
      if (url.isEmpty) {
        throw const ChatImageLoadException('missing image artifact');
      }
      try {
        final result = await api.fetchBytes(url);
        return _ensureNonEmpty(result.bytes);
      } on PreviewStreamException catch (error) {
        if (!error.isTicketExpired) rethrow;
        manifest = await api.createManifest(target);
        url = manifest.artifacts.primaryImage?.url?.trim() ?? '';
        if (url.isEmpty) {
          throw const ChatImageLoadException('missing image artifact');
        }
        final result = await api.fetchBytes(url);
        return _ensureNonEmpty(result.bytes);
      }
    } on GatewayApiException catch (error) {
      throw _mapGatewayError(error);
    } on ChatImageLoadException {
      rethrow;
    } catch (_) {
      throw const ChatImageLoadException('image load failed');
    } finally {
      api.close();
    }
  }

  Uint8List _ensureNonEmpty(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const ChatImageLoadException('empty image response');
    }
    if (bytes.length > maxImageBytes) {
      throw const ChatImageLoadException('image too large');
    }
    return bytes;
  }
}

ChatImageBytesLoader _unavailableChatImageLoader(String reason) {
  return (src, {sessionId, workspaceId}) async {
    throw ChatImageLoadException(reason);
  };
}

/// 按显式 `hostId` 构造的聊天图片加载器：复用该电脑的鉴权客户端与有界缓存。
///
/// family 按电脑实例隔离加载器，缓存 key 也包含 `hostKey = hostId`，
/// 多电脑图片缓存互不串用。
final chatImageLoaderForHostProvider =
    Provider.family<ChatImageBytesLoader, String>((ref, hostId) {
      final services = ref.watch(appServicesProvider);
      final profile = ref.watch(hostProfileProvider(hostId));
      final baseUrl = (profile?.preferredBaseUrl ?? '').trim();
      if (profile == null || baseUrl.isEmpty) {
        return _unavailableChatImageLoader('no active host');
      }
      HostApiClient client;
      try {
        client = services.hostHub.apiClientFor(profile.hostId);
      } catch (_) {
        try {
          client = services.configureHost(profile);
        } catch (_) {
          return _unavailableChatImageLoader('host client unavailable');
        }
      }
      final loader = HttpChatImageBytesLoader(
        hostApiClient: client,
        baseUrl: baseUrl,
        hostKey: profile.hostId,
        cache: _sharedChatImageCache,
      );
      return loader.load;
    });

/// 兼容旧调用方的图片加载器：取电脑列表第一台（不读取全局激活态）。
final chatImageLoaderProvider = Provider<ChatImageBytesLoader>((ref) {
  final hosts = ref.watch(hostsNotifierProvider.select((s) => s.hosts));
  if (hosts.isEmpty) {
    return _unavailableChatImageLoader('no active host');
  }
  return ref.watch(chatImageLoaderForHostProvider(hosts.first.hostId));
});

/// Markdown 内联图片：紧凑占位加载 → 压缩缩略图淡入 → 点击查看未压缩原图。
class ChatMarkdownImage extends ConsumerStatefulWidget {
  const ChatMarkdownImage({
    super.key,
    required this.src,
    this.hostId,
    this.sessionId,
    this.workspaceId,
    this.loadBytes,
    this.requestedWidth,
    this.requestedHeight,
  });

  final String src;
  final String? hostId;
  final String? sessionId;
  final String? workspaceId;
  final ChatImageBytesLoader? loadBytes;
  final double? requestedWidth;
  final double? requestedHeight;

  @override
  ConsumerState<ChatMarkdownImage> createState() => _ChatMarkdownImageState();
}

class _ChatMarkdownImageState extends ConsumerState<ChatMarkdownImage> {
  Uint8List? _bytes;
  Object? _error;
  bool _loading = true;
  int _requestId = 0;
  bool _decodeFailureScheduled = false;

  @override
  void initState() {
    super.initState();
    _beginLoad();
  }

  @override
  void didUpdateWidget(covariant ChatMarkdownImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src != widget.src ||
        oldWidget.hostId != widget.hostId ||
        oldWidget.sessionId != widget.sessionId ||
        oldWidget.workspaceId != widget.workspaceId ||
        oldWidget.loadBytes != widget.loadBytes) {
      setState(_beginLoad);
    }
  }

  void _beginLoad() {
    final cleaned = cleanChatImageSrc(widget.src);
    final requestId = ++_requestId;
    _decodeFailureScheduled = false;
    _bytes = null;
    _error = null;
    _loading = true;
    if (cleaned.isEmpty) {
      _loading = false;
      _error = const ChatImageLoadException('empty image source');
      return;
    }
    final sessionId = _trimOrNull(widget.sessionId);
    final workspaceId = _trimOrNull(widget.workspaceId);
    final Future<Uint8List> pending;
    try {
      final ChatImageBytesLoader loader = widget.loadBytes ?? _resolveLoader();
      pending = loader(cleaned, sessionId: sessionId, workspaceId: workspaceId);
    } catch (error) {
      _loading = false;
      _error = error;
      return;
    }
    pending.then<void>(
      (bytes) {
        if (!mounted || requestId != _requestId) return;
        if (bytes.isEmpty) {
          setState(() {
            _loading = false;
            _error = const ChatImageLoadException('empty image data');
          });
          return;
        }
        setState(() {
          _loading = false;
          _bytes = bytes;
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted || requestId != _requestId) return;
        setState(() {
          _loading = false;
          _error = error;
        });
      },
    );
  }

  ChatImageBytesLoader _resolveLoader() {
    final hostId = widget.hostId?.trim() ?? '';
    if (hostId.isNotEmpty) {
      return ref.read(chatImageLoaderForHostProvider(hostId));
    }
    return ref.read(chatImageLoaderProvider);
  }

  String? _trimOrNull(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  void _retry() {
    setState(_beginLoad);
  }

  void _scheduleDecodeFailure(Object error) {
    if (_decodeFailureScheduled) return;
    _decodeFailureScheduled = true;
    final requestId = _requestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || requestId != _requestId) return;
      if (_bytes == null && _error != null) return;
      setState(() {
        _bytes = null;
        _loading = false;
        _error = error;
      });
    });
  }

  void _openViewer(
    BuildContext context,
    Uint8List bytes, {
    required bool isSvg,
    required String fileName,
  }) {
    openChatImagePreview(
      context,
      bytes: bytes,
      isSvg: isSvg,
      fileName: fileName,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loadBytes == null) {
      final hostId = widget.hostId?.trim() ?? '';
      if (hostId.isNotEmpty) {
        ref.watch(chatImageLoaderForHostProvider(hostId));
      } else {
        ref.watch(chatImageLoaderProvider);
      }
    }
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final cleaned = cleanChatImageSrc(widget.src);
    final fileName = chatImageFileName(cleaned);
    final screenMaxWidth = math.min(
      MediaQuery.sizeOf(context).width * 0.82,
      380.0,
    );
    final requestedWidth = widget.requestedWidth;
    final requestedHeight = widget.requestedHeight;
    final maxWidth = requestedWidth != null && requestedWidth > 0
        ? math.min(screenMaxWidth, requestedWidth)
        : screenMaxWidth;
    final maxHeight = requestedHeight != null && requestedHeight > 0
        ? math.min(280.0, requestedHeight)
        : 280.0;

    final Widget child;
    if (_loading) {
      child = _buildLoading(tokens, maxWidth);
    } else if (_bytes != null && _error == null) {
      child = _buildLoaded(
        context,
        tokens,
        l10n,
        bytes: _bytes!,
        cleaned: cleaned,
        fileName: fileName,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      );
    } else {
      child = _buildErrorCard(tokens, l10n, error: _error, fileName: fileName);
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerLeft,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: child,
      ),
    );
  }

  Widget _buildLoading(KimiTokens tokens, double maxWidth) {
    return SizedBox(
      key: const ValueKey('chat-md-image-loading'),
      width: math.min(260.0, maxWidth),
      height: 140,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tokens.bgElevated,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: tokens.brand,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDecodingPlaceholder(KimiTokens tokens, double maxWidth) {
    return Container(
      key: const ValueKey('chat-md-image-decoding'),
      width: math.min(220.0, maxWidth),
      height: 132,
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
    );
  }

  Widget _buildLoaded(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n, {
    required Uint8List bytes,
    required String cleaned,
    required String fileName,
    required double maxWidth,
    required double maxHeight,
  }) {
    final isSvg = isSvgChatImageSrc(cleaned) || looksLikeSvgBytes(bytes);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (maxWidth * dpr).round().clamp(160, 1280);

    Widget content;
    if (isSvg) {
      content = SvgPicture.memory(
        bytes,
        key: ValueKey('chat-md-image-svg-$cleaned'),
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          _scheduleDecodeFailure(error);
          return const SizedBox.shrink();
        },
      );
    } else {
      content = Image.memory(
        bytes,
        key: ValueKey('chat-md-image-bytes-$cleaned'),
        fit: BoxFit.contain,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: frame == null
                ? _buildDecodingPlaceholder(tokens, maxWidth)
                : KeyedSubtree(
                    key: const ValueKey('chat-md-image-frame'),
                    child: child,
                  ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          _scheduleDecodeFailure(error);
          return const SizedBox.shrink();
        },
      );
    }

    return ClipPath(
      key: const ValueKey('chat-md-image-loaded'),
      clipper: ShapeBorderClipper(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () =>
            _openViewer(context, bytes, isSvg: isSvg, fileName: fileName),
        child: Stack(
          children: <Widget>[
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                maxHeight: maxHeight,
              ),
              child: content,
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Semantics(
                button: true,
                label: l10n.chatImageViewOriginal,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x73000000),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l10n.chatImageOriginal,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(
    KimiTokens tokens,
    AppLocalizations l10n, {
    required Object? error,
    required String fileName,
  }) {
    final outOfScope = error is ChatImageLoadException && error.isAccessDenied;
    final message = outOfScope
        ? l10n.chatImageOutOfScope
        : l10n.chatImageUnavailable;
    final label = fileName.isEmpty ? message : '$message · $fileName';
    return Container(
      key: const ValueKey('chat-md-image-error'),
      height: 80,
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: ShapeDecoration(
        color: tokens.bgElevated,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: tokens.textTertiary,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(width: 2),
          TextButton(
            key: const ValueKey('chat-md-image-retry'),
            style: TextButton.styleFrom(
              minimumSize: const Size(40, 32),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              foregroundColor: tokens.brand,
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            onPressed: _retry,
            child: Text(l10n.commonRetry),
          ),
        ],
      ),
    );
  }
}

/// 全屏原图查看器：未下采样的原始完整尺寸解码 + 缩放 + 双击切换。
/// 大图查看器返回守卫：GoRouter 声明式 popRoute 不经过 PopScope，因此用
/// BackButtonListener 在路由分发前拦截——首次返回放行给路由关闭大图，后续在
/// 守卫存活期间内的连续返回直接吞掉，避免穿透退出底层会话路由。
class ImagePreviewBackGuard extends StatefulWidget {
  const ImagePreviewBackGuard({super.key, required this.child});

  final Widget child;

  @override
  State<ImagePreviewBackGuard> createState() => _ImagePreviewBackGuardState();
}

class _ImagePreviewBackGuardState extends State<ImagePreviewBackGuard> {
  bool _consumedBack = false;

  Future<bool> _onBackRouter() async {
    if (_consumedBack) return true;
    _consumedBack = true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final hasRouter = Router.maybeOf(context)?.backButtonDispatcher != null;
    if (hasRouter) {
      return BackButtonListener(
        onBackButtonPressed: _onBackRouter,
        child: widget.child,
      );
    }
    return PopScope(
      canPop: !_consumedBack,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && !_consumedBack && mounted) {
          setState(() => _consumedBack = true);
        }
      },
      child: widget.child,
    );
  }
}

class ChatMarkdownImageViewer extends StatefulWidget {
  const ChatMarkdownImageViewer({
    super.key,
    required this.bytes,
    required this.isSvg,
    this.fileName = '',
    this.heroTag,
  });

  final Uint8List bytes;
  final bool isSvg;
  final String fileName;
  final String? heroTag;

  @override
  State<ChatMarkdownImageViewer> createState() =>
      _ChatMarkdownImageViewerState();
}

class _ChatMarkdownImageViewerState extends State<ChatMarkdownImageViewer> {
  final TransformationController _transformationController =
      TransformationController();

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if (scale > 1.05) {
      _transformationController.value = Matrix4.identity();
    } else {
      _transformationController.value = Matrix4.diagonal3Values(2.5, 2.5, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final Widget image = widget.isSvg
        ? SvgPicture.memory(
            widget.bytes,
            key: const ValueKey('chat-md-image-viewer-image'),
            fit: BoxFit.contain,
          )
        : Image.memory(
            widget.bytes,
            key: const ValueKey('chat-md-image-viewer-image'),
            fit: BoxFit.contain,
            gaplessPlayback: true,
          );
    return ImagePreviewBackGuard(
      child: Scaffold(
        key: const ValueKey('chat-md-image-viewer'),
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: _toggleZoom,
                child: InteractiveViewer(
                  key: const ValueKey('chat-md-image-viewer-zoom'),
                  transformationController: _transformationController,
                  minScale: 0.5,
                  maxScale: 8.0,
                  panEnabled: true,
                  scaleEnabled: true,
                  child: Center(
                    child: widget.heroTag != null
                        ? Hero(tag: widget.heroTag!, child: image)
                        : image,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Semantics(
                    button: true,
                    label: l10n.commonBack,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      elevation: 0,
                      child: InkWell(
                        key: const ValueKey('chat-md-image-viewer-back'),
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).maybePop(),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.fileName.isNotEmpty)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: 16,
                      left: 24,
                      right: 24,
                    ),
                    child: Text(
                      widget.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xB3FFFFFF),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
