import 'package:material_ui/material_ui.dart';

/// 会话详情专用滚动控制器：键盘弹收（视口高度变化）时在布局当帧补偿滚动偏移。
///
/// 目标行为（对齐 Codex / Claude 移动端）：
/// - 键盘顶起输入框时，消息流作为一个整体随输入框同步上移，当前阅读位置与输入框的相对关系不变；
/// - 键盘收起时同步回落，不依赖系统对新 `maxScrollExtent` 的事后硬 clamp；
/// - 底部浮层内胶囊/状态条增减只改变底部身位，不改变视口高度，因此不额外平移当前阅读位置；
/// - 用户拖拽滚动与初次锚点恢复期间不做自动补偿，避免跟手或锚点恢复打架。
class ChatAnchorScrollController extends ScrollController {
  ChatAnchorScrollController({required this.shouldCompensate});

  final bool Function() shouldCompensate;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _ChatAnchorScrollPosition(
      physics: physics,
      context: context,
      oldPosition: oldPosition,
      owner: this,
    );
  }
}

class _ChatAnchorScrollPosition extends ScrollPositionWithSingleContext {
  _ChatAnchorScrollPosition({
    required super.physics,
    required super.context,
    required super.oldPosition,
    required this.owner,
  });

  final ChatAnchorScrollController owner;

  @override
  bool correctForNewDimensions(
    ScrollMetrics oldPosition,
    ScrollMetrics newPosition,
  ) {
    final viewportDelta =
        oldPosition.viewportDimension - newPosition.viewportDimension;
    if (viewportDelta.abs() > 0.01 &&
        owner.shouldCompensate() &&
        activity is! DragScrollActivity) {
      final target = (pixels + viewportDelta)
          .clamp(newPosition.minScrollExtent, newPosition.maxScrollExtent)
          .toDouble();
      if ((target - pixels).abs() > 0.01) {
        correctPixels(target);
        return false;
      }
    }
    return super.correctForNewDimensions(oldPosition, newPosition);
  }
}
