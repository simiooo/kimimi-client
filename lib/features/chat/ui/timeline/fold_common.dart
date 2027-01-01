import 'package:material_ui/material_ui.dart';

const Duration kFoldExpandDuration = Duration(milliseconds: 200);

Widget foldChevron(bool expanded, {double size = 16, Color? color}) {
  return Icon(
    expanded ? Icons.expand_more : Icons.chevron_right,
    size: size,
    color: color,
  );
}
