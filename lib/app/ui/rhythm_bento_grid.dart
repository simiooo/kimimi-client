import 'package:material_ui/material_ui.dart';

import 'stagger_in.dart';

/// 节奏网格容器：强调卡跨满整行，其余按列重复成对排布，形成「1 宽 + N 小」的视觉节奏。
class RhythmBentoGrid extends StatelessWidget {
  const RhythmBentoGrid({
    super.key,
    required this.children,
    this.rhythmPeriod = 4,
    this.spacing = 10,
    this.shrinkWrap = true,
    this.aspectRatio = 1.15,
    this.crossAxisCount = 2,
    this.featuredIndices = const <int>{0},
    this.animateEntrance = true,
  });

  final List<Widget> children;
  final int rhythmPeriod;
  final double spacing;
  final bool shrinkWrap;
  final double aspectRatio;
  final int crossAxisCount;

  /// 跨满整行的强调卡下标；为空时按每 [rhythmPeriod] 项取一个。
  final Set<int> featuredIndices;
  final bool animateEntrance;

  bool _isFeatured(int index) {
    if (featuredIndices.isNotEmpty) return featuredIndices.contains(index);
    return rhythmPeriod > 0 && index % rhythmPeriod == 0;
  }

  Widget _decorate(int index, Widget child) {
    return animateEntrance ? StaggerIn(index: index, child: child) : child;
  }

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final columns = crossAxisCount < 1 ? 1 : crossAxisCount;
    final blocks = <Widget>[];
    final regular = <int>[];

    void flushRegular() {
      if (regular.isEmpty) return;
      for (var start = 0; start < regular.length; start += columns) {
        final rowChildren = <Widget>[];
        for (var col = 0; col < columns; col++) {
          final position = start + col;
          if (col > 0) rowChildren.add(SizedBox(width: spacing));
          rowChildren.add(
            Expanded(
              child: position < regular.length
                  ? AspectRatio(
                      aspectRatio: aspectRatio,
                      child: _decorate(
                        regular[position],
                        children[regular[position]],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          );
        }
        if (blocks.isNotEmpty) blocks.add(SizedBox(height: spacing));
        blocks.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: rowChildren,
          ),
        );
      }
      regular.clear();
    }

    for (var i = 0; i < children.length; i++) {
      if (_isFeatured(i)) {
        flushRegular();
        if (blocks.isNotEmpty) blocks.add(SizedBox(height: spacing));
        blocks.add(
          AspectRatio(
            aspectRatio: aspectRatio * 1.85,
            child: _decorate(i, children[i]),
          ),
        );
      } else {
        regular.add(i);
      }
    }
    flushRegular();

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
    if (shrinkWrap) return content;
    return SingleChildScrollView(child: content);
  }
}
