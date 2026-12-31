/// Kimi 远程客户端「完整 Composer 输入框」feature 对外 barrel。
library;

export 'controller/composer_draft_controller.dart'
    show ComposerDraftController, ComposerTextDiff, computeTextDiff;
export 'controller/mention_text_editing_controller.dart'
    show MentionTextEditingController;
export 'data/attachment_pickers.dart'
    show
        DefaultFilePickerAdapter,
        DefaultImageSourcePicker,
        FilePickerAdapter,
        ImageSourcePicker,
        PickedAttachment,
        inferAttachmentKind,
        inferMimeType;
export 'data/draft_file_store.dart' show DraftFileStore;
export 'data/mention_data_source.dart'
    show CallbackMentionDataSource, HostMentionDataSource, MentionDataSource;
export 'domain/composer_models.dart';
export 'domain/draft_scope.dart' show DraftScope, DraftScopeKeys;
export 'state/composer_draft_registry.dart'
    show ComposerControllerFactory, ComposerDraftRegistry;
export 'state/composer_providers.dart'
    show composerDatabaseProvider, composerDraftRegistryProvider;
export 'ui/attachment_detail_sheet.dart'
    show showAttachmentDetailSheet, AttachmentDetailSheet;
export 'ui/attachment_preview_dialog.dart' show showAttachmentPreviewDialog;
export 'ui/attachment_strip.dart' show AttachmentStrip;
export 'ui/command_panel.dart'
    show CommandPanel, CommandPanelSelection, showCommandPanel;
export 'ui/composer_bar.dart' show ComposerBar, ComposerBarState;
export 'ui/composer_widget.dart' show ComposerWidget;
export 'ui/mention_panel.dart' show MentionPanel, showMentionPanel;
export 'ui/model_thinking_sheet.dart'
    show ModelThinkingSheet, showModelThinkingSheet;
export 'ui/online_editors_bar.dart'
    show OnlineEditorsBar, showOnlineEditorsSheet;
