/// 侧聊标签项模型（对应 Gateway `side_chats` 表 / 前端标签条数据）。
class SideChatTabItem {
  const SideChatTabItem({
    required this.agentId,
    required this.title,
    this.isActive = false,
    this.busy = false,
  });

  final String agentId;
  final String title;
  final bool isActive;

  /// 侧聊 agent 是否正在运行（标签右上角忙碌小点）。
  final bool busy;

  SideChatTabItem copyWith({
    String? agentId,
    String? title,
    bool? isActive,
    bool? busy,
  }) {
    return SideChatTabItem(
      agentId: agentId ?? this.agentId,
      title: title ?? this.title,
      isActive: isActive ?? this.isActive,
      busy: busy ?? this.busy,
    );
  }
}
