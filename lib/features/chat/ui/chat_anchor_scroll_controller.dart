import 'package:material_ui/material_ui.dart';

/// 会话详情专用滚动控制器：键盘弹收（视口高度变化）时在布局当帧补偿滚动偏移。
///
/// 目标行为（对齐 Codex / Claude 移动端）：
/// - 键盘顶起输入框时，消息流作为一个整体随输入框同步上移，当前阅读位置与输入框的相对关系不变；
/// - 键盘收起时同步回落，不依赖系统对新 `maxScrollExtent` 的事后硬 clamp；
/// - 底部浮层内胶囊/状态条增减只改变底部身位，不改变视口高度，因此不额外平移当前阅读位置；
/// - 仅在列表完全静止（IdleScrollActivity）时补偿：拖拽/按住/惯性滑动期间不干预手指跟手与物理模拟，
///   且补偿后返回 true 一次确认尺寸，避免触发 Viewport 额外重排循环。
class ChatAnchorScrollController extends ScrollController {
  ChatAnchorScrollController({
    required this.shouldCompensate,
    this.shouldFollowContent,
  });

  final bool Function() shouldCompensate;

  /// 内容或底部内边距尺寸变化时是否保持贴底（同一布局帧内补偿偏移）。
  final bool Function()? shouldFollowContent;

  bool isUserInteractingWithList({bool touchActive = false}) {
    for (final p in positions) {
      if (p is _ChatAnchorScrollPosition) {
        return p.isUserInteracting(touchActive);
      }
    }
    return touchActive;
  }

  void pinToBottom() {
    for (final p in positions) {
      if (p is _ChatAnchorScrollPosition) {
        p.pinToPixels(p.maxScrollExtent);
      }
    }
  }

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
  double? _compensatedViewportDimension;

  bool isUserInteracting(bool touchActive) {
    if (touchActive) return true;
    final current = activity;
    if (current is DragScrollActivity || current is HoldScrollActivity) {
      return true;
    }
    return current is BallisticScrollActivity && current.velocity.abs() > 1.0;
  }

  void pinToPixels(double value) {
    if (activity is! IdleScrollActivity) {
      goIdle();
    }
    if (pixels != value) {
      final oldPixels = pixels;
      forcePixels(value);
      didStartScroll();
      didUpdateScrollPositionBy(pixels - oldPixels);
      didEndScroll();
    }
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final accepted = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    if (accepted) {
      _compensatedViewportDimension = null;
    }
    return accepted;
  }

  @override
  bool correctForNewDimensions(
    ScrollMetrics oldPosition,
    ScrollMetrics newPosition,
  ) {
    if (activity is IdleScrollActivity) {
      if (owner.shouldFollowContent?.call() ?? false) {
        final distanceFromBottom = oldPosition.maxScrollExtent - pixels;
        final target = (newPosition.maxScrollExtent - distanceFromBottom)
            .clamp(newPosition.minScrollExtent, newPosition.maxScrollExtent)
            .toDouble();
        if ((target - pixels).abs() > 0.01) {
          correctPixels(target);
          return false;
        }
      }

      final viewport = newPosition.viewportDimension;
      final viewportDelta = oldPosition.viewportDimension - viewport;
      final skipViewport =
          _compensatedViewportDimension != null &&
          (viewport - _compensatedViewportDimension!).abs() < 0.5;
      if (!skipViewport &&
          viewportDelta.abs() > 0.01 &&
          owner.shouldCompensate()) {
        _compensatedViewportDimension = viewport;
        final target = (pixels + viewportDelta)
            .clamp(newPosition.minScrollExtent, newPosition.maxScrollExtent)
            .toDouble();
        if ((target - pixels).abs() > 0.01) {
          correctPixels(target);
          return false;
        }
      }
    }
    return super.correctForNewDimensions(oldPosition, newPosition);
  }
}
