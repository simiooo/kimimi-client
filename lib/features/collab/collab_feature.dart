/// Kimi 远程客户端「多人协同草稿同步与在线状态桥」feature 对外 barrel。
library;

export 'domain/collab_models.dart';
export 'domain/collab_state_vector.dart'
    show decodeCollaboratorStateVector, isStateVectorSubset;
export 'session/collab_room_session.dart'
    show CollabRoomSession, kComposerNonLocalOrigins;
export 'session/collab_session_manager.dart'
    show CollabSessionHandle, CollabSessionManager;
export 'transport/collab_transport.dart'
    show CollabTransport, GatewaySocketCollabTransport;
export 'ui/collab_status_chip.dart' show CollabStatusChip;
