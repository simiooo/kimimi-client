import 'package:material_ui/material_ui.dart';

/// 会话详情专用滚动控制器：键盘弹收与前插历史时在布局当帧补偿滚动偏移。
///
/// 目标行为（对齐 Codex / Claude 移动端）：
/// - 键盘顶起输入框时，消息流作为一个整体随输入框同步上移，当前阅读位置与输入框的相对关系不变；
/// - 键盘收起时同步回落，不依赖系统对新 `maxScrollExtent` 的事后硬 clamp；
/// - 底部浮层内胶囊/状态条增减只改变底部身位，不改变视口高度，因此不额外平移当前阅读位置；
/// - 键盘与贴底跟随仅在列表静止（IdleScrollActivity）时补偿，拖拽/按住/惯性滑动不干预；
/// - 前插历史通过布局期 `correctBy` 同帧重排把加载前可见锚点保持在原视口位置，避免画出错位帧。
///   且补偿后返回 true 一次确认尺寸，避免触发 Viewport 额外重排循环。
class ChatAnchorScrollController extends ScrollController {
  ChatAnchorScrollController({
    required this.shouldCompensate,
    this.shouldFollowContent,
    this.shouldKeepPrependHold,
    this.estimatePrependHoldTargetPixels,
  });

  final bool Function() shouldCompensate;

  /// 内容或底部内边距尺寸变化时是否保持贴底（同一布局帧内补偿偏移）。
  final bool Function()? shouldFollowContent;

  /// 前插历史保持锚点时，是否仍允许继续校正（用户触摸、恢复位置等时返回 false）。
  final bool Function()? shouldKeepPrependHold;

  /// 计算把锚点条目移回目标视口偏移所需的像素位置；无法估算时返回 null。
  final double? Function(String anchorKey, double targetTopOffset)?
  estimatePrependHoldTargetPixels;

  _ChatPrependAnchorHold? _prependHold;

  bool get hasPrependHold => _prependHold != null;

  /// 在更早历史即将前插、但尚未布局新列表时调用，锁定当前可见锚点位置。
  void beginPrependHold({
    required String anchorKey,
    required double topOffset,
  }) {
    _prependHold = _ChatPrependAnchorHold(
      anchorKey: anchorKey,
      topOffset: topOffset,
    );
  }

  /// 标记前插数据已到达，下一轮布局精确落位后即可释放锚点保持。
  void markPrependHoldDataArrived() {
    final hold = _prependHold;
    if (hold != null) hold.dataArrived = true;
  }

  /// 数据尚未返回时用户继续滚动，同步刷新保持目标为当前可见锚点。
  void updatePrependHoldTarget({
    required String anchorKey,
    required double topOffset,
  }) {
    final hold = _prependHold;
    if (hold == null || hold.dataArrived) return;
    hold.anchorKey = anchorKey;
    hold.topOffset = topOffset;
  }

  void clearPrependHold() {
    _prependHold = null;
  }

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

class _ChatPrependAnchorHold {
  _ChatPrependAnchorHold({required this.anchorKey, required this.topOffset});

  String anchorKey;
  double topOffset;
  bool dataArrived = false;
  int attempts = 0;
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
    final hold = owner._prependHold;
    if (hold != null) {
      final keep =
          hold.attempts < 24 && (owner.shouldKeepPrependHold?.call() ?? true);
      if (!keep) {
        owner.clearPrependHold();
      } else {
        final canCorrect = hold.dataArrived
            ? (activity is IdleScrollActivity ||
                  activity is DragScrollActivity ||
                  activity is HoldScrollActivity)
            : activity is IdleScrollActivity;
        if (canCorrect) {
          final target = owner.estimatePrependHoldTargetPixels?.call(
            hold.anchorKey,
            hold.topOffset,
          );
          if (target != null && target.isFinite) {
            final clamped = target
                .clamp(newPosition.minScrollExtent, newPosition.maxScrollExtent)
                .toDouble();
            if ((clamped - pixels).abs() > 0.05) {
              hold.attempts++;
              // correctBy 会标记收到修正，保证 Viewport 当帧重排后再次进入本方法复核。
              correctBy(clamped - pixels);
              return false;
            }
            if (hold.dataArrived) {
              owner.clearPrependHold();
            }
          }
        }
      }
    }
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
