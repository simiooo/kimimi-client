/// 对话领域层统一出口（`fl-chat-domain` / FL-R1）。
///
/// 只导出公开领域 API：不可变模型、ConversationState、纯函数 Reducer、
/// 对话状态派生、Layer 3 时间线投影与上下文占用模型。
library;

export 'context_usage.dart';
export 'conversation_reducer.dart';
export 'conversation_state.dart';
export 'conversation_status.dart';
export 'item_model.dart';
export 'optimistic_model.dart';
export 'queue_model.dart';
export 'timeline_projection.dart';
export 'turn_model.dart';
