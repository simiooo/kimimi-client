import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import 'package:ulid/ulid.dart';

/// 生产默认图片编辑器调起：用 `ProImageEditor` 打开源图，导出 PNG 字节
/// 写入临时文件并返回新文件绝对路径（母本不被修改；调用方随后复制进
/// 草稿私有目录）。测试应注入 fake launcher 避免平台插件。
Future<String?> launchProImageEditor(
  BuildContext context,
  String sourceFilePath,
) async {
  final completer = Completer<String?>();
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (routeContext) {
        return ProImageEditor.file(
          File(sourceFilePath),
          callbacks: ProImageEditorCallbacks(
            onImageEditingComplete: (Uint8List bytes) async {
              try {
                final tempDir = await getTemporaryDirectory();
                final outPath = p.join(
                  tempDir.path,
                  'composer_edit_${Ulid().toString()}.png',
                );
                await File(outPath).writeAsBytes(bytes, flush: true);
                if (!completer.isCompleted) completer.complete(outPath);
              } catch (error, stack) {
                if (!completer.isCompleted) {
                  completer.completeError(error, stack);
                }
              } finally {
                if (routeContext.mounted) {
                  Navigator.of(routeContext).pop();
                }
              }
            },
            onCloseEditor: (_) {
              if (!completer.isCompleted) completer.complete(null);
            },
          ),
        );
      },
    ),
  );
  if (!completer.isCompleted) completer.complete(null);
  return completer.future;
}
