import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di/app_providers.dart';
import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../core/api/host_api_client.dart';
import '../../../l10n/l10n.dart';
import '../../composer/domain/composer_models.dart' show formatFileSize;
import '../../hosts/state/hosts_providers.dart';
import 'chat_image_preview_route.dart';
import 'chat_markdown_image.dart';

bool _nonEmpty(dynamic v) => v is String && v.trim().isNotEmpty;

String bubbleAttachmentRawName(Map<String, dynamic> attachment) {
  for (final key in const <String>[
    'name',
    'file_name',
    'filename',
    'path',
    'file_path',
  ]) {
    final v = attachment[key];
    if (_nonEmpty(v)) return v.trim();
  }
  return '';
}

/// 气泡内附件展示名（组件侧负责单行省略）。
String bubbleAttachmentName(
  Map<String, dynamic> attachment,
  AppLocalizations l10n,
) {
  for (final key in const <String>['name', 'file_name', 'filename', 'title']) {
    final v = attachment[key];
    if (_nonEmpty(v)) return v.trim();
  }
  final raw = bubbleAttachmentRawName(attachment);
  if (raw.isNotEmpty) {
    final clean = raw.split('?').first;
    final last = clean.split('/').last;
    if (last.isNotEmpty) return last;
  }
  for (final key in const <String>['url']) {
    final v = attachment[key];
    if (_nonEmpty(v)) {
      final last = v.trim().split('?').first.split('/').last;
      if (last.isNotEmpty) return last;
    }
  }
  return l10n.chatAttachmentFallback;
}

String? _mimeOf(Map<String, dynamic> attachment) {
  for (final key in const <String>[
    'mime_type',
    'mimeType',
    'content_type',
    'type',
  ]) {
    final v = attachment[key];
    if (_nonEmpty(v) && v.contains('/')) return v.trim().toLowerCase();
  }
  return null;
}

/// 图片判定兼容上游 `kind: image`、MIME 以及扩展名（不再只查 `type`）。
bool bubbleAttachmentIsImage(Map<String, dynamic> attachment) {
  final kind = (attachment['kind'] ?? '').toString().trim().toLowerCase();
  if (kind == 'image' || kind == 'photo' || kind == 'picture') return true;
  final mime = _mimeOf(attachment);
  if (mime != null && mime.startsWith('image/')) return true;
  final name = bubbleAttachmentRawName(attachment).toLowerCase();
  const exts = <String>[
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.svg',
    '.heic',
    '.avif',
  ];
  return exts.any(name.endsWith);
}

String bubbleAttachmentFileId(Map<String, dynamic> attachment) {
  final id = attachment['file_id'] ?? attachment['fileId'];
  return id is String ? id.trim() : '';
}

/// 图片加载 src：显式 url/src 优先，否则按上游 file_id 走会话媒体代理，再回退路径。
String? bubbleAttachmentImageSrc(
  Map<String, dynamic> attachment, {
  String? sessionId,
}) {
  for (final key in const <String>['src', 'url', 'download_url']) {
    final v = attachment[key];
    if (_nonEmpty(v)) return v.trim();
  }
  final fileId = bubbleAttachmentFileId(attachment);
  final sid = (sessionId ?? '').trim();
  if (fileId.isNotEmpty && sid.isNotEmpty) {
    return '/api/v1/sessions/${Uri.encodeComponent(sid)}/media/${Uri.encodeComponent(fileId)}';
  }
  for (final key in const <String>['path', 'file_path', 'local_path']) {
    final v = attachment[key];
    if (_nonEmpty(v)) return v.trim();
  }
  return null;
}

class BubbleAttachmentMeta {
  const BubbleAttachmentMeta({this.sizeBytes, this.mimeType, this.fileName});

  final int? sizeBytes;
  final String? mimeType;
  final String? fileName;
}

typedef BubbleAttachmentMetaLoader = Future<BubbleAttachmentMeta> Function(
  Map<String, dynamic> attachment,
);

HostApiClient? _resolveHostClient(WidgetRef ref, String? hostId) {
  final services = ref.read(appServicesProvider);
  final hid = (hostId ?? '').trim();
  if (hid.isNotEmpty) {
    try {
      return services.hostHub.apiClientFor(hid);
    } catch (_) {
      final profile = ref.read(hostProfileProvider(hid));
      if (profile != null) {
        try {
          return services.configureHost(profile);
        } catch (_) {}
      }
    }
  }
  try {
    final hosts = ref.read(hostsNotifierProvider).hosts;
    if (hosts.isNotEmpty) {
      return services.hostHub.apiClientFor(hosts.first.hostId);
    }
  } catch (_) {}
  return null;
}

Future<BubbleAttachmentMeta> _defaultMetaLoader(
  WidgetRef ref, {
  required String? hostId,
  required String? sessionId,
  required Map<String, dynamic> attachment,
}) async {
  final sizeRaw =
      attachment['size'] ?? attachment['size_bytes'] ?? attachment['file_size'];
  int? size;
  if (sizeRaw is num) {
    size = sizeRaw.toInt();
  } else if (sizeRaw is String) {
    size = int.tryParse(sizeRaw);
  }
  String? mime = _mimeOf(attachment);
  String? name;
  final fileId = bubbleAttachmentFileId(attachment);
  final sid = (sessionId ?? '').trim();
  if (fileId.isNotEmpty && sid.isNotEmpty) {
    final client = _resolveHostClient(ref, hostId);
    if (client != null) {
      try {
        final path =
            '/api/v1/sessions/${Uri.encodeComponent(sid)}/media/${Uri.encodeComponent(fileId)}';
        final response = await client.rawDio.head<dynamic>(
          path,
          options: Options(
            receiveTimeout: const Duration(seconds: 10),
            validateStatus: (s) => s != null && s >= 200 && s < 300,
          ),
        );
        final cl = response.headers.value('content-length');
        final parsed = cl == null ? null : int.tryParse(cl);
        if (parsed != null && parsed > 0) size = parsed;
        final ct = response.headers.value('content-type');
        if (ct != null && ct.isNotEmpty) mime = ct.split(';').first.trim();
        final cd = response.headers.value('content-disposition');
        if (cd != null) {
          final m = RegExp(r'filename="?([^";]+)"?').firstMatch(cd);
          if (m != null) name = m.group(1);
        }
      } catch (_) {
        // 元信息请求失败时保留本地已知字段。
      }
    }
  }
  return BubbleAttachmentMeta(sizeBytes: size, mimeType: mime, fileName: name);
}

/// 用户消息与乐观气泡内的附件容器：Wrap 自动换行、最大宽度约束、单项不换行。
/// 图片渲染缩略图并点开大图查看器；文件附件点开完整名称与元信息详情弹层。
class BubbleAttachmentGallery extends ConsumerStatefulWidget {
  const BubbleAttachmentGallery({
    super.key,
    required this.attachments,
    this.hostId,
    this.sessionId,
    this.workspaceId,
    this.loadBytes,
    this.metaLoader,
    this.maxWidth = 264,
    this.heroScope,
  });

  final List<Map<String, dynamic>> attachments;
  final String? hostId;
  final String? sessionId;
  final String? workspaceId;
  final ChatImageBytesLoader? loadBytes;
  final BubbleAttachmentMetaLoader? metaLoader;
  final double maxWidth;
  final String? heroScope;

  @override
  ConsumerState<BubbleAttachmentGallery> createState() =>
      _BubbleAttachmentGalleryState();
}

class _BubbleAttachmentGalleryState
    extends ConsumerState<BubbleAttachmentGallery> {
  int _cacheEpoch = 0;

  Future<void> _openFileDetail(Map<String, dynamic> attachment) async {
    final metaLoader =
        widget.metaLoader ??
        (Map<String, dynamic> a) => _defaultMetaLoader(
          ref,
          hostId: widget.hostId,
          sessionId: widget.sessionId,
          attachment: a,
        );
    await showGentleSheet<void>(
      context,
      titleRow: Text(L10n.of(context).compAttDetailTitle),
      child: BubbleAttachmentDetailSheet(
        attachment: attachment,
        metaLoader: metaLoader,
        onClearCache: () {
          final src = bubbleAttachmentImageSrc(
            attachment,
            sessionId: widget.sessionId,
          );
          if (src != null) {
            evictSharedChatImageCache(
              src: src,
              hostKey: widget.hostId,
              sessionId: widget.sessionId,
            );
          }
          if (mounted) setState(() => _cacheEpoch++);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attachments = widget.attachments;
    if (attachments.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (var index = 0; index < attachments.length; index++)
            if (bubbleAttachmentIsImage(attachments[index]))
              _BubbleImageThumb(
                key: ValueKey<String>(
                  'bubble-img-${bubbleAttachmentFileId(attachments[index])}-${bubbleAttachmentImageSrc(attachments[index], sessionId: widget.sessionId) ?? ''}',
                ),
                heroTag:
                    'bubble-img-hero-${widget.heroScope ?? identityHashCode(this)}-$index-${bubbleAttachmentFileId(attachments[index])}',
                attachment: attachments[index],
                sessionId: widget.sessionId,
                workspaceId: widget.workspaceId,
                hostId: widget.hostId,
                loadBytes: widget.loadBytes,
                cacheEpoch: _cacheEpoch,
                single: attachments.length == 1,
                metaLoader: widget.metaLoader,
              )
            else
              _BubbleFileChip(
                attachment: attachments[index],
                onTap: () => _openFileDetail(attachments[index]),
              ),
        ],
      ),
    );
  }
}

class _BubbleImageThumb extends ConsumerStatefulWidget {
  const _BubbleImageThumb({
    super.key,
    required this.attachment,
    required this.sessionId,
    required this.workspaceId,
    required this.hostId,
    required this.loadBytes,
    required this.cacheEpoch,
    required this.single,
    this.metaLoader,
    this.heroTag,
  });

  final Map<String, dynamic> attachment;
  final String? sessionId;
  final String? workspaceId;
  final String? hostId;
  final ChatImageBytesLoader? loadBytes;
  final int cacheEpoch;
  final bool single;
  final BubbleAttachmentMetaLoader? metaLoader;
  final String? heroTag;

  @override
  ConsumerState<_BubbleImageThumb> createState() => _BubbleImageThumbState();
}

class _BubbleImageThumbState extends ConsumerState<_BubbleImageThumb> {
  Uint8List? _bytes;
  bool _loading = true;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _beginLoad();
  }

  @override
  void didUpdateWidget(covariant _BubbleImageThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheEpoch != widget.cacheEpoch ||
        bubbleAttachmentImageSrc(
              oldWidget.attachment,
              sessionId: oldWidget.sessionId,
            ) !=
            bubbleAttachmentImageSrc(
              widget.attachment,
              sessionId: widget.sessionId,
            ) ||
        oldWidget.loadBytes != widget.loadBytes) {
      setState(_beginLoad);
    }
  }

  ChatImageBytesLoader _resolveLoader() {
    if (widget.loadBytes != null) return widget.loadBytes!;
    final hostId = (widget.hostId ?? '').trim();
    if (hostId.isNotEmpty) {
      return ref.read(chatImageLoaderForHostProvider(hostId));
    }
    return ref.read(chatImageLoaderProvider);
  }

  void _beginLoad() {
    final src = bubbleAttachmentImageSrc(
      widget.attachment,
      sessionId: widget.sessionId,
    );
    final requestId = ++_requestId;
    _bytes = null;
    _loading = true;
    if (src == null || src.trim().isEmpty) {
      _loading = false;
      return;
    }
    final sessionId = (widget.sessionId ?? '').trim();
    final workspaceId = (widget.workspaceId ?? '').trim();
    try {
      _resolveLoader()(
        src,
        sessionId: sessionId,
        workspaceId: workspaceId,
      ).then<void>(
        (bytes) {
          if (!mounted || requestId != _requestId) return;
          if (bytes.isEmpty) {
            setState(() {
              _loading = false;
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
          });
        },
      );
    } catch (error) {
      _loading = false;
    }
  }

  void _openViewer(Uint8List bytes, String name) {
    final lower = name.toLowerCase();
    final isSvg = lower.endsWith('.svg');
    openChatImagePreview(
      context,
      bytes: bytes,
      isSvg: isSvg,
      fileName: name,
      heroTag: widget.heroTag,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final name = bubbleAttachmentName(widget.attachment, l10n);
    final width = widget.single ? 112.0 : 80.0;
    final height = widget.single ? 112.0 : 80.0;

    Widget content;
    final bytes = _bytes;
    if (bytes != null && bytes.isNotEmpty) {
      content = GestureDetector(
        key: const Key('bubble-image-thumb'),
        onTap: () => _openViewer(bytes, name),
        child: _wrapHero(
          Image.memory(
            bytes,
            fit: BoxFit.cover,
            cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                .round(),
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stack) => _errorState(tokens, l10n),
          ),
        ),
      );
    } else if (_loading) {
      content = Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: tokens.brand),
        ),
      );
    } else {
      content = _errorState(tokens, l10n);
    }

    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: tokens.bgCanvas,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  Widget _wrapHero(Widget child) {
    final tag = widget.heroTag;
    if (tag == null || tag.isEmpty) return child;
    return Hero(tag: tag, child: child);
  }

  Widget _errorState(KimiTokens tokens, AppLocalizations l10n) {
    return InkWell(
      key: const Key('bubble-image-retry'),
      onTap: () => setState(_beginLoad),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.broken_image_outlined,
              size: 22,
              color: tokens.textTertiary,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.commonRetry,
              style: TextStyle(fontSize: 11, color: tokens.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _BubbleFileChip extends StatelessWidget {
  const _BubbleFileChip({required this.attachment, required this.onTap});

  final Map<String, dynamic> attachment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final name = bubbleAttachmentName(attachment, l10n);
    final kind = (attachment['kind'] ?? '').toString().toLowerCase();
    final icon = kind == 'video'
        ? Icons.videocam_outlined
        : Icons.attach_file_rounded;
    return Material(
      color: tokens.bgCanvas,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: tokens.brand),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 156),
                child: Text(
                  name,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 已发送消息中的附件详情与管理弹层：展示完整名称与人类可读元信息。
/// 为避免历史消息 `file_id` 悬空形成幽灵引用，不删除被控端源文件，
/// 管理操作提供复制文件名与安全清理本机预览缓存。
class BubbleAttachmentDetailSheet extends ConsumerStatefulWidget {
  const BubbleAttachmentDetailSheet({
    super.key,
    required this.attachment,
    required this.metaLoader,
    this.onClearCache,
  });

  final Map<String, dynamic> attachment;
  final BubbleAttachmentMetaLoader metaLoader;
  final VoidCallback? onClearCache;

  @override
  ConsumerState<BubbleAttachmentDetailSheet> createState() =>
      _BubbleAttachmentDetailSheetState();
}

class _BubbleAttachmentDetailSheetState
    extends ConsumerState<BubbleAttachmentDetailSheet> {
  BubbleAttachmentMeta? _meta;
  bool _loadingMeta = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final rawSize =
        widget.attachment['size'] ?? widget.attachment['size_bytes'];
    final localSize = rawSize is num
        ? rawSize.toInt()
        : (rawSize is String ? int.tryParse(rawSize) : null);
    _meta = BubbleAttachmentMeta(
      sizeBytes: localSize,
      mimeType: _mimeOf(widget.attachment),
    );
    _loadingMeta = true;
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    try {
      final meta = await widget.metaLoader(widget.attachment);
      if (!mounted) return;
      setState(() {
        _meta = meta;
        _loadingMeta = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMeta = false);
    }
  }

  String _kindLabel(AppLocalizations l10n) {
    final a = widget.attachment;
    if (bubbleAttachmentIsImage(a)) return l10n.compAttKindImage;
    final kind = (a['kind'] ?? '').toString().toLowerCase();
    if (kind == 'video') return l10n.compAttKindVideo;
    final name = bubbleAttachmentName(a, l10n).toLowerCase();
    if (name.endsWith('.zip') ||
        name.endsWith('.tar') ||
        name.endsWith('.gz') ||
        name.endsWith('.7z') ||
        name.endsWith('.rar')) {
      return l10n.compAttKindArchive;
    }
    final mime = (_meta?.mimeType ?? _mimeOf(a) ?? '').toLowerCase();
    if (mime.contains('pdf') ||
        mime.contains('text') ||
        mime.contains('markdown') ||
        name.endsWith('.md') ||
        name.endsWith('.txt') ||
        name.endsWith('.doc') ||
        name.endsWith('.docx')) {
      return l10n.compAttKindDocument;
    }
    return l10n.compAttKindFile;
  }

  String _kindWithTag(AppLocalizations l10n) {
    final name = bubbleAttachmentName(widget.attachment, l10n);
    final dot = name.lastIndexOf('.');
    final base = _kindLabel(l10n);
    if (dot > 0 && dot < name.length - 1 && name.length - dot <= 7) {
      return '$base · ${name.substring(dot + 1).toUpperCase()}';
    }
    return base;
  }

  Future<void> _clearCache() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final doneMsg = L10n.of(context).bubbleAttCacheCleared;
    try {
      widget.onClearCache?.call();
    } finally {
      if (mounted) {
        Navigator.of(context).pop();
        messenger.showSnackBar(SnackBar(content: Text(doneMsg)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final name = bubbleAttachmentName(widget.attachment, l10n);
    final fullName = _meta?.fileName != null && _meta!.fileName!.isNotEmpty
        ? _meta!.fileName!
        : name;
    final size = _meta?.sizeBytes;
    final sizeText = size != null && size > 0
        ? formatFileSize(size)
        : (_loadingMeta ? '…' : '—');
    final mime = _meta?.mimeType ?? _mimeOf(widget.attachment);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: ShapeDecoration(
                color: tokens.bgMuted,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Icon(
                Icons.insert_drive_file_outlined,
                size: 22,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SelectableText(
                key: const Key('bubble-attachment-full-name'),
                fullName,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: tokens.textPrimary,
                ),
              ),
            ),
            IconButton(
              key: const Key('bubble-att-copy-button'),
              tooltip: l10n.chatCopy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: fullName));
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(l10n.chatCopied)));
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: ShapeDecoration(
            color: tokens.bgMuted,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _InfoRow(label: l10n.compAttMetaType, value: _kindWithTag(l10n)),
              _InfoRow(
                key: const Key('bubble-att-size-row'),
                label: l10n.compAttMetaSize,
                value: sizeText,
              ),
              if (mime != null && mime.isNotEmpty)
                _InfoRow(label: 'MIME', value: mime),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            key: const Key('bubble-att-clear-cache'),
            onPressed: _busy ? null : _clearCache,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cleaning_services_outlined, size: 18),
            label: Text(l10n.bubbleAttClearCache),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: tokens.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
