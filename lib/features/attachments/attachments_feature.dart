/// Kimi 远程客户端「附件/图片上传协调器」feature 对外 barrel。
library;

export 'api/attachment_api.dart' show AttachmentApi;
export 'api/gateway_attachment_api.dart'
    show
        GatewayAttachmentApi,
        codeAttachmentMissing,
        codeAttachmentNotFound,
        codeTenantForbidden,
        codeUploadOffsetMismatch,
        codeUploadTooLarge,
        codeValidationFailed;
export 'coordinator/attachment_upload_coordinator.dart'
    show
        AttachmentUploadCoordinator,
        DatabasePendingUploadSource,
        PendingAttachmentRecord,
        PendingAttachmentSource,
        PendingUploadsProvider,
        buildUploadTaskRequestFromAttachment,
        listPendingAttachmentsFromRepository;
export 'domain/attachment_exceptions.dart';
export 'domain/attachment_models.dart';
export 'domain/attachment_state_sink.dart'
    show
        AttachmentStateSink,
        ComposerAttachmentStateSink,
        DatabaseAttachmentStateSink;
export 'service/attachment_upload_service.dart'
    show AttachmentTaskControl, AttachmentUploadService;
