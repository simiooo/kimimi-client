import 'dart:typed_data';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_markdown_image.dart';

const String kChatImagePreviewRoutePath = '/image-preview';

/// 图片查看器路由参数（通过 GoRouter `extra` 传递已解码字节与元信息）。
class ChatImagePreviewArgs {
  const ChatImagePreviewArgs({
    required this.bytes,
    required this.isSvg,
    this.fileName = '',
    this.sourceRect,
  });

  final Uint8List bytes;
  final bool isSvg;
  final String fileName;
  final Rect? sourceRect;
}

/// 统一图片预览入口：优先推入 GoRouter 注册的 `/image-preview` 路由，
/// 由路由栈与系统返回键管理；仅在非 GoRouter 测试环境中回退本地 Navigator。
Future<void> openChatImagePreview(
  BuildContext context, {
  required Uint8List bytes,
  required bool isSvg,
  String fileName = '',
  Rect? sourceRect,
}) {
  if (GoRouter.maybeOf(context) != null) {
    return context.push<void>(
      kChatImagePreviewRoutePath,
      extra: ChatImagePreviewArgs(
        bytes: bytes,
        isSvg: isSvg,
        fileName: fileName,
        sourceRect: sourceRect,
      ),
    );
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => ChatMarkdownImageViewer(
        bytes: bytes,
        isSvg: isSvg,
        fileName: fileName,
        sourceRect: sourceRect,
      ),
    ),
  );
}

/// 路由页面工厂（注册在 `lib/app/router.dart` 顶层 GoRoute 上）。
Widget buildChatImagePreviewRoutePage(GoRouterState state) {
  final extra = state.extra;
  if (extra is ChatImagePreviewArgs) {
    return ChatMarkdownImageViewer(
      bytes: extra.bytes,
      isSvg: extra.isSvg,
      fileName: extra.fileName,
      sourceRect: extra.sourceRect,
    );
  }
  if (extra is Widget) {
    return ImagePreviewBackGuard(
      child: Scaffold(backgroundColor: Colors.black, body: extra),
    );
  }
  return const Scaffold(backgroundColor: Colors.black, body: SizedBox.shrink());
}
