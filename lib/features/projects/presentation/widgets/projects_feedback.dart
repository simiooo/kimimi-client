import 'package:material_ui/material_ui.dart';

/// 项目列表相关页面统一的轻提示：先收起旧提示，避免堆叠。
void showProjectsSnack(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
