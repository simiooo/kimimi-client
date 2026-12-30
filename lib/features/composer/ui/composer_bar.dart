import 'dart:async';

import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ulid/ulid.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../controller/composer_draft_controller.dart';
import '../controller/mention_text_editing_controller.dart';
import '../data/attachment_pickers.dart';
import '../data/mention_data_source.dart';
import '../data/pro_image_editor_launcher.dart';
import '../domain/composer_models.dart';
import 'attachment_preview_dialog.dart';
import 'attachment_strip.dart';
import 'command_panel.dart';
import 'mention_panel.dart';
import 'model_thinking_sheet.dart';
import 'online_editors_bar.dart';

/// 纯 Widget 输入框（显式接收 controller，便于 widget test 直接注入内存实例）。
///
/// 综合了文本 CRDT 编辑、mention/命令胶囊、横滑附件条、模型/思考 pill、
/// 运行中发送方式（队列/插队）、发送防连点闩锁与失败内联重试。
class ComposerBar extends StatefulWidget {
  const ComposerBar({
    super.key,
    required this.draftController,
    required this.onSubmit,
    this.onBuiltinAction,
    this.onStop,
    this.isSessionBusy = false,
    this.currentModel,
    this.currentThinking,
    this.models = const <ComposerModelOption>[],
    this.onModelThinkingChanged,
    this.mentionDataSource,
    this.imagePicker,
    this.filePicker,
    this.imageEditorLauncher,
    this.onRetryUploadAttachment,
    this.onPreviewAttachment,
    this.onlineEditors = const <EditorPresence>[],
    this.onCursorSelectionChanged,
    this.allowPendingAttachmentSend = false,
    this.onSaveAndClose,
  });

  final ComposerDraftController draftController;
  final PromptSubmitHandler onSubmit;
  final BuiltinActionSubmitHandler? onBuiltinAction;
  final VoidCallback? onStop;
  final bool isSessionBusy;
  final String? currentModel;
  final String? currentThinking;
  final List<ComposerModelOption> models;
  final ValueChanged<ModelThinkingSelection>? onModelThinkingChanged;
  final MentionDataSource? mentionDataSource;
  final ImageSourcePicker? imagePicker;
  final FilePickerAdapter? filePicker;

  /// 图片编辑调起回调；默认使用 ProImageEditor。
  final ImageEditorLauncher? imageEditorLauncher;
  final ValueChanged<String>? onRetryUploadAttachment;
  final ValueChanged<ComposerAttachment>? onPreviewAttachment;
  final List<EditorPresence> onlineEditors;
  final void Function(int base, int extent)? onCursorSelectionChanged;
  final bool allowPendingAttachmentSend;
  final VoidCallback? onSaveAndClose;

  @override
  State<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends State<ComposerBar> with WidgetsBindingObserver {
  late MentionTextEditingController _textController;
  late final TextEditingController _commandArgController;
  final FocusNode _focusNode = FocusNode();
  late TextEditingValue _lastValue;
  bool _syncingFromDraft = false;
  bool _syncingArg = false;

  bool _sending = false;
  String? _sendError;
  String? _retryPromptId;

  bool _panelOpen = false;
  int? _mentionTriggerOffset;
  int? _commandTriggerOffset;

  String? _selectedModel;
  String? _selectedThinking;

  @override
  void initState() {
    super.initState();
    _selectedModel = widget.currentModel;
    _selectedThinking = widget.currentThinking;
    _commandArgController = TextEditingController();
    final draft = widget.draftController;
    _textController = MentionTextEditingController(
      text: draft.displayText,
      sourceMap: draft.sourceMap,
      remotePresences: widget.onlineEditors,
    );
    _lastValue = _textController.value;
    _textController.addListener(_handleTextControllerChanged);
    draft.addListener(_handleDraftChanged);
    _syncCommandArg(draft);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant ComposerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.draftController, widget.draftController)) {
      oldWidget.draftController.removeListener(_handleDraftChanged);
      unawaited(oldWidget.draftController.flush());
      final draft = widget.draftController;
      _textController.removeListener(_handleTextControllerChanged);
      _syncingFromDraft = true;
      try {
        _textController.updateVisuals(
          sourceMap: draft.sourceMap,
          remotePresences: widget.onlineEditors,
        );
        _textController.value = TextEditingValue(
          text: draft.displayText,
          selection: TextSelection(
            baseOffset: draft.selectionBase.clamp(0, draft.displayLength),
            extentOffset: draft.selectionExtent.clamp(0, draft.displayLength),
          ),
        );
        _lastValue = _textController.value;
      } finally {
        _syncingFromDraft = false;
      }
      _textController.addListener(_handleTextControllerChanged);
      draft.addListener(_handleDraftChanged);
      _syncCommandArg(draft);
      _sendError = null;
      _retryPromptId = null;
    } else {
      if (oldWidget.onlineEditors != widget.onlineEditors) {
        _textController.updateVisuals(remotePresences: widget.onlineEditors);
      }
      if (oldWidget.currentModel != widget.currentModel) {
        _selectedModel = widget.currentModel;
      }
      if (oldWidget.currentThinking != widget.currentThinking) {
        _selectedThinking = widget.currentThinking;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textController.removeListener(_handleTextControllerChanged);
    widget.draftController.removeListener(_handleDraftChanged);
    unawaited(widget.draftController.flush());
    _textController.dispose();
    _commandArgController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(widget.draftController.flush());
    }
  }

  void _syncCommandArg(ComposerDraftController draft) {
    final argText = draft.commandState.builtinActionDraftArg ?? '';
    if (_commandArgController.text == argText) return;
    _syncingArg = true;
    try {
      _commandArgController.value = TextEditingValue(
        text: argText,
        selection: TextSelection.collapsed(offset: argText.length),
      );
    } finally {
      _syncingArg = false;
    }
  }

  void _handleDraftChanged() {
    if (!mounted) return;
    final draft = widget.draftController;
    _syncingFromDraft = true;
    try {
      _textController.updateVisuals(
        sourceMap: draft.sourceMap,
        remotePresences: widget.onlineEditors,
      );
      final newText = draft.displayText;
      if (_textController.text != newText) {
        final base = draft.selectionBase.clamp(0, newText.length);
        final extent = draft.selectionExtent.clamp(0, newText.length);
        _textController.value = TextEditingValue(
          text: newText,
          selection: TextSelection(baseOffset: base, extentOffset: extent),
          composing: TextRange.empty,
        );
        _lastValue = _textController.value;
      }
    } finally {
      _syncingFromDraft = false;
    }
    _syncCommandArg(draft);
    setState(() {});
  }

  void _handleTextControllerChanged() {
    if (_syncingFromDraft) return;
    final current = _textController.value;
    final old = _lastValue;
    if (current == old) return;
    _lastValue = current;
    widget.draftController.handleEditingValueChanged(old, current);
    var updated = _textController.value;
    if (updated == current) {
      final draft = widget.draftController;
      final snappedBase = draft.selectionBase.clamp(0, updated.text.length);
      final snappedExtent = draft.selectionExtent.clamp(0, updated.text.length);
      if (updated.selection.isValid &&
          (updated.selection.baseOffset != snappedBase ||
              updated.selection.extentOffset != snappedExtent) &&
          updated.selection.baseOffset != -1 &&
          updated.selection.extentOffset != -1) {
        _syncingFromDraft = true;
        try {
          updated = updated.copyWith(
            selection: TextSelection(
              baseOffset: snappedBase,
              extentOffset: snappedExtent,
            ),
          );
          _textController.value = updated;
        } finally {
          _syncingFromDraft = false;
        }
      }
    }
    if (updated != current) {
      _lastValue = updated;
    }
    final selection = updated.selection;
    if (selection.isValid) {
      widget.onCursorSelectionChanged?.call(
        selection.baseOffset,
        selection.extentOffset,
      );
    }
    _detectAutoPanels(old, current);
  }

  void _detectAutoPanels(TextEditingValue oldValue, TextEditingValue newValue) {
    if (_panelOpen) return;
    if (!newValue.selection.isCollapsed) return;
    if (newValue.text.length != oldValue.text.length + 1) return;
    final diff = computeTextDiff(oldValue.text, newValue.text);
    final inserted = diff.insertText;
    final cursor = newValue.selection.baseOffset;
    if (cursor <= 0 || cursor > newValue.text.length) return;
    final before = cursor >= 2
        ? newValue.text.substring(cursor - 2, cursor - 1)
        : '';
    if (inserted == '@' && newValue.text[cursor - 1] == '@') {
      if (cursor == 1 || before.trim().isEmpty) {
        final triggerOffset = cursor - 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_panelOpen) {
            _openMentionPanel(triggerOffset: triggerOffset);
          }
        });
      }
    } else if (inserted == '/' && newValue.text[cursor - 1] == '/') {
      if (cursor == 1 || before == '\n') {
        final triggerOffset = cursor - 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_panelOpen) {
            _openCommandPanel(triggerOffset: triggerOffset);
          }
        });
      }
    }
  }

  MentionDataSource _mentionDataSource() =>
      widget.mentionDataSource ?? HostMentionDataSource();

  void _removeTriggerChar(int? offset, String expectedChar) {
    if (offset == null) return;
    final draft = widget.draftController;
    final text = draft.displayText;
    if (offset < 0 || offset >= text.length) return;
    if (text.substring(offset, offset + 1) != expectedChar) return;
    final newText = text.replaceRange(offset, offset + 1, '');
    draft.applyDisplayEdit(
      newText,
      baseOffset: offset,
      extentOffset: offset,
      notify: true,
    );
  }

  Future<void> _openMentionPanel({int? triggerOffset}) async {
    if (_panelOpen) return;
    _panelOpen = true;
    _mentionTriggerOffset = triggerOffset;
    try {
      final candidate = await showMentionPanel(
        context,
        dataSource: _mentionDataSource(),
      );
      if (!mounted) return;
      if (candidate != null) {
        final offset = _mentionTriggerOffset;
        if (offset != null) {
          _removeTriggerChar(offset, '@');
        }
        final insertAt = offset ?? _currentCursorOffset();
        widget.draftController.insertMention(
          candidate,
          displayOffset: insertAt,
        );
        _focusNode.requestFocus();
      }
    } finally {
      _mentionTriggerOffset = null;
      _panelOpen = false;
    }
  }

  Future<void> _openCommandPanel({int? triggerOffset}) async {
    if (_panelOpen) return;
    _panelOpen = true;
    _commandTriggerOffset = triggerOffset;
    try {
      final selection = await showCommandPanel(
        context,
        dataSource: _mentionDataSource(),
      );
      if (!mounted) return;
      if (selection != null) {
        final offset = _commandTriggerOffset;
        if (offset != null) {
          _removeTriggerChar(offset, '/');
        }
        final draft = widget.draftController;
        final builtin = selection.builtin;
        if (builtin != null) {
          draft.selectBuiltinAction(
            builtin.action,
            displayLabel: builtin.displayLabel,
            draftArg: '',
          );
        } else if (selection.skill != null) {
          final skill = selection.skill!;
          draft.selectSkill(
            name: skill.name,
            path: skill.path,
            sourceKind: 'skill',
            args: '',
          );
        }
      }
    } finally {
      _commandTriggerOffset = null;
      _panelOpen = false;
    }
  }

  int _currentCursorOffset() {
    final selection = _textController.selection;
    if (!selection.isValid) return widget.draftController.displayText.length;
    final base = selection.baseOffset;
    return base < 0
        ? widget.draftController.displayText.length
        : base.clamp(0, widget.draftController.displayText.length);
  }

  Future<void> _openAddSheet() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 8),
              ListTile(
                key: const Key('composer-add-camera'),
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(L10n.of(sheetContext).compAttachCamera),
                onTap: () => Navigator.of(sheetContext).pop('camera'),
              ),
              ListTile(
                key: const Key('composer-add-gallery'),
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(L10n.of(sheetContext).compAttachGallery),
                onTap: () => Navigator.of(sheetContext).pop('gallery'),
              ),
              ListTile(
                key: const Key('composer-add-file'),
                leading: const Icon(Icons.attach_file),
                title: Text(L10n.of(sheetContext).compAttachFile),
                onTap: () => Navigator.of(sheetContext).pop('file'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (!mounted || source == null) return;
    try {
      List<PickedAttachment> picked = const <PickedAttachment>[];
      if (source == 'camera') {
        final picker = widget.imagePicker ?? DefaultImageSourcePicker();
        picked = await picker.pickImages(fromCamera: true);
      } else if (source == 'gallery') {
        final picker = widget.imagePicker ?? DefaultImageSourcePicker();
        picked = await picker.pickImages();
      } else {
        final picker = widget.filePicker ?? DefaultFilePickerAdapter();
        picked = await picker.pickFiles();
      }
      if (!mounted || picked.isEmpty) return;
      await widget.draftController.addPickedAttachments(picked);
    } catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _sendError = L10n.of(context)
                .compAddAttachmentFailed(_describeError(error)),
      );
    }
  }

  Future<void> _openModelSheet() async {
    final result = await showModelThinkingSheet(
      context,
      models: widget.models,
      currentModel: _selectedModel ?? widget.currentModel,
      currentThinking: _selectedThinking ?? widget.currentThinking,
    );
    if (!mounted || result == null) return;
    setState(() {
      _selectedModel = result.modelId;
      _selectedThinking = result.thinking;
    });
    widget.onModelThinkingChanged?.call(result);
  }

  Future<void> _openSendModeSheet() async {
    final current = widget.draftController.sendMode;
    final selected = await showModalBottomSheet<RunningSendMode>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 8),
              ListTile(
                key: const Key('send-mode-queue'),
                leading: const Icon(Icons.queue_outlined),
                title: Text(L10n.of(sheetContext).compSendModeQueueTitle),
                subtitle: Text(L10n.of(sheetContext).compSendModeQueueSubtitle),
                trailing: current == RunningSendMode.queue
                    ? const Icon(Icons.check)
                    : null,
                onTap: () =>
                    Navigator.of(sheetContext).pop(RunningSendMode.queue),
              ),
              ListTile(
                key: const Key('send-mode-steer'),
                leading: const Icon(Icons.alt_route),
                title: Text(L10n.of(sheetContext).compSendModeSteerTitle),
                subtitle: Text(L10n.of(sheetContext).compSendModeSteerSubtitle),
                trailing: current == RunningSendMode.steer
                    ? const Icon(Icons.check)
                    : null,
                onTap: () =>
                    Navigator.of(sheetContext).pop(RunningSendMode.steer),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (!mounted || selected == null) return;
    await widget.draftController.setSendMode(selected);
  }

  Future<void> _editAttachmentImage(ComposerAttachment attachment) async {
    if (!attachment.isImage) return;
    if (attachment.originalLocalPath.isEmpty) return;
    try {
      final sourceFile = await widget.draftController.fileStore.resolveFile(
        attachment.originalLocalPath,
      );
      final launcher =
          widget.imageEditorLauncher ??
          (String path) => launchProImageEditor(context, path);
      final editedPath = await launcher(sourceFile.path);
      if (editedPath == null || editedPath.isEmpty) return;
      await widget.draftController.applyEditedImage(
        attId: attachment.attId,
        editedFilePath: editedPath,
      );
    } catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _sendError = L10n.of(context)
                .compImageEditFailed(_describeError(error)),
      );
    }
  }

  Future<void> _openPreview(ComposerAttachment attachment, int index) async {
    if (widget.onPreviewAttachment != null) {
      widget.onPreviewAttachment!(attachment);
      return;
    }
    final attachments = widget.draftController.attachments;
    await showAttachmentPreviewDialog(
      context,
      attachments: attachments,
      fileStore: widget.draftController.fileStore,
      initialIndex: index,
    );
  }

  String _describeError(Object error) {
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.substring('Exception: '.length);
    }
    return text.isEmpty ? L10n.current.compSendFailedRetry : text;
  }

  bool get _hasPendingAttachments {
    if (widget.allowPendingAttachmentSend) return false;
    return widget.draftController.attachments.any((a) => !a.isReadyForSend);
  }

  bool get _canSendNow {
    final draft = widget.draftController;
    final hasContent =
        draft.wireText.trim().isNotEmpty ||
        draft.attachments.isNotEmpty ||
        draft.commandState.isActive;
    return hasContent && !_hasPendingAttachments;
  }

  ComposerSubmitRequest _buildRequest(
    ComposerSnapshotForSend snapshot,
    String promptId,
  ) {
    final action = snapshot.isBuiltinAction
        ? ComposerBuiltinAction(
            action: snapshot.builtinAction!,
            arg: snapshot.builtinActionArg ?? '',
          )
        : null;
    return ComposerSubmitRequest(
      promptId: promptId,
      scope: widget.draftController.scope,
      wireText: snapshot.wireText,
      displayText: snapshot.displayText,
      content: snapshot.content,
      skills: snapshot.skillsJson.isEmpty ? null : snapshot.skillsJson,
      commandAction: action,
      delivery: snapshot.delivery,
      clientYjsUpdate: snapshot.fullUpdateBase64,
      attachments: snapshot.attachments,
      commandState: snapshot.commandState,
    );
  }

  Future<void> _handleSend({String? fixedPromptId}) async {
    if (_sending) return;
    final draft = widget.draftController;
    if (!draft.isLoaded) {
      await draft.load();
      if (!mounted) return;
    }
    if (_hasPendingAttachments) return;
    final promptId = fixedPromptId ?? Ulid().toString();
    final snapshot = draft.snapshotForSend(promptId: promptId);
    if (!snapshot.hasSendableContent) return;
    if (snapshot.hasPendingAttachments && !widget.allowPendingAttachmentSend) {
      return;
    }
    final request = _buildRequest(snapshot, promptId);

    // 同步闩锁：必须在第一个 await 之前置位，防同一帧连点。
    _sending = true;
    _sendError = null;
    if (mounted) setState(() {});
    try {
      ComposerSubmitResult result;
      if (request.commandAction != null) {
        final handler = widget.onBuiltinAction;
        if (handler == null) {
          result = ComposerSubmitResult.failure(
            L10n.current.compMissingBuiltinHandler,
          );
        } else {
          result = await handler(
            request.commandAction!.action,
            request.commandAction!.arg,
            request,
          );
        }
      } else {
        result = await widget.onSubmit(request);
      }
      if (!mounted) return;
      if (result.isSuccess) {
        _retryPromptId = null;
        _sendError = null;
        await draft.applySendSuccess(
          request: request,
          updatedDocStateBase64: result.updatedDocStateBase64,
        );
      } else {
        _retryPromptId = promptId;
        final message = result.errorMessage?.trim() ?? '';
        _sendError = message.isEmpty
            ? L10n.current.compSendFailedRetry
            : message;
      }
    } catch (error) {
      if (!mounted) return;
      _retryPromptId = promptId;
      _sendError = _describeError(error);
    } finally {
      _sending = false;
      if (mounted) setState(() {});
    }
  }

  String _modelPillLabel(AppLocalizations l10n) {
    final model = (_selectedModel ?? widget.currentModel)?.trim() ?? '';
    final thinking =
        (_selectedThinking ?? widget.currentThinking)?.trim() ?? '';
    if (model.isEmpty) return l10n.compSelectModel;
    final short = model.contains('/')
        ? model
              .split('/')
              .lastWhere((part) => part.isNotEmpty, orElse: () => model)
        : model;
    return thinking.isEmpty ? short : '$short · $thinking';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final draft = widget.draftController;
    final command = draft.commandState;
    final pendingAttachments = _hasPendingAttachments;
    final canSend = _canSendNow;

    return Container(
      key: const Key('composer-bar-container'),
      decoration: BoxDecoration(
        color: tokens.bgCanvas,
        border: Border(top: BorderSide(color: tokens.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.onlineEditors.isNotEmpty)
              OnlineEditorsBar(
                presences: widget.onlineEditors,
                onTap: () => showOnlineEditorsSheet(
                  context,
                  presences: widget.onlineEditors,
                ),
              ),
            if (_sendError != null) _buildErrorBar(tokens),
            if (command.isActive) _buildCommandBar(tokens, command),
            if (draft.attachments.isNotEmpty)
              AttachmentStrip(
                attachments: draft.attachments,
                fileStore: draft.fileStore,
                onRemove: (attId) => unawaited(draft.removeAttachment(attId)),
                onRetry: (attId) {
                  widget.onRetryUploadAttachment?.call(attId);
                  unawaited(draft.retryAttachmentUpload(attId));
                },
                onPreview: (attachment, index) =>
                    unawaited(_openPreview(attachment, index)),
                onEditImage: (attachment) =>
                    unawaited(_editAttachmentImage(attachment)),
                onRestoreOriginal: (attachment) =>
                    unawaited(draft.restoreOriginalImage(attachment.attId)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: TextField(
                key: const Key('composer-text-field'),
                controller: _textController,
                focusNode: _focusNode,
                minLines: 1,
                maxLines: 6,
                textInputAction: TextInputAction.newline,
                style: TextStyle(
                  fontSize: tokens.fontBase,
                  color: tokens.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: l10n.compInputHint,
                  hintStyle: TextStyle(color: tokens.textTertiary),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                ),
              ),
            ),
            if (pendingAttachments)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: Text(
                  l10n.compAttachmentPendingHint,
                  key: const Key('composer-attachment-pending-hint'),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.warning,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _ToolbarIconButton(
                            key: const Key('composer-add-button'),
                            icon: Icons.add,
                            tooltip: l10n.compAddAttachmentTooltip,
                            onTap: _openAddSheet,
                          ),
                          _ToolbarIconButton(
                            key: const Key('composer-mention-button'),
                            icon: Icons.alternate_email,
                            tooltip: l10n.compMentionTooltip,
                            onTap: () => _openMentionPanel(),
                          ),
                          _ToolbarIconButton(
                            key: const Key('composer-command-button'),
                            icon: Icons.code,
                            tooltip: l10n.compCommandTooltip,
                            onTap: () => _openCommandPanel(),
                          ),
                          const SizedBox(width: 2),
                          InkWell(
                            key: const Key('composer-model-pill'),
                            borderRadius: BorderRadius.circular(
                              tokens.radiusPill,
                            ),
                            onTap: _openModelSheet,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.bgSurface,
                                borderRadius: BorderRadius.circular(
                                  tokens.radiusPill,
                                ),
                                border: Border.all(color: tokens.borderSubtle),
                              ),
                              child: Text(
                                _modelPillLabel(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: tokens.fontXs,
                                  color: tokens.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            key: const Key('composer-send-mode-button'),
                            borderRadius: BorderRadius.circular(
                              tokens.radiusPill,
                            ),
                            onTap: _openSendModeSheet,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.bgSurface,
                                borderRadius: BorderRadius.circular(
                                  tokens.radiusPill,
                                ),
                                border: Border.all(color: tokens.borderSubtle),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    draft.sendMode == RunningSendMode.queue
                                        ? Icons.queue_outlined
                                        : Icons.alt_route,
                                    size: 13,
                                    color: tokens.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    draft.sendMode == RunningSendMode.queue
                                        ? l10n.compSendModeQueueShort
                                        : l10n.compSendModeSteerShort,
                                    style: TextStyle(
                                      fontSize: tokens.fontXs,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.isSessionBusy && widget.onStop != null)
                    IconButton(
                      key: const Key('composer-stop-button'),
                      tooltip: l10n.compStopTooltip,
                      onPressed: widget.onStop,
                      icon: Icon(Icons.stop_circle_outlined),
                      color: tokens.danger,
                      visualDensity: VisualDensity.compact,
                    ),
                  IconButton(
                    key: const Key('composer-send-button'),
                    tooltip: widget.isSessionBusy
                        ? (draft.sendMode == RunningSendMode.queue
                              ? l10n.compSendQueueTooltip
                              : l10n.compSendSteerTooltip)
                        : l10n.compSendTooltip,
                    onPressed: (!canSend || _sending)
                        ? null
                        : () => _handleSend(),
                    icon: _sending
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: tokens.brand,
                            ),
                          )
                        : Icon(Icons.arrow_upward),
                    color: tokens.brand,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBar(KimiTokens tokens) {
    return Container(
      key: const Key('composer-send-error'),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, size: 16, color: tokens.danger),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _sendError!,
                  key: const Key('composer-send-error-message'),
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    color: tokens.danger,
                  ),
                ),
                Text(
                  L10n.of(context).compDraftAutosaved,
                  key: const Key('composer-draft-autosaved-hint'),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            key: const Key('composer-retry-send-button'),
            onPressed: _sending
                ? null
                : () => _handleSend(fixedPromptId: _retryPromptId),
            child: Text(L10n.of(context).commonRetry),
          ),
          if (widget.onSaveAndClose != null)
            TextButton(
              key: const Key('composer-save-close-button'),
              onPressed: widget.onSaveAndClose,
              child: Text(L10n.of(context).compSaveDraftAndClose),
            ),
        ],
      ),
    );
  }

  Widget _buildCommandBar(KimiTokens tokens, ComposerCommandState command) {
    final builtin = command.isBuiltinActionMode;
    final builtinHint = builtin
        ? _builtinArgHint(command.builtinAction!, L10n.of(context))
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Wrap(
        key: const Key('composer-command-chips'),
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          InputChip(
            key: const Key('composer-command-chip'),
            label: Text(command.displayLabel),
            avatar: builtin
                ? const Icon(Icons.bolt, size: 16)
                : const Icon(Icons.auto_awesome_outlined, size: 16),
            onDeleted: widget.draftController.clearCommandState,
            visualDensity: VisualDensity.compact,
          ),
          for (final skill in command.selectedSkills)
            InputChip(
              key: Key('composer-skill-chip-${skill.name}'),
              label: Text('⚡ ${skill.name}'),
              onDeleted: () => widget.draftController.removeSkill(skill.name),
              visualDensity: VisualDensity.compact,
            ),
          if (builtin && builtinHint != null)
            SizedBox(
              width: 200,
              height: 34,
              child: TextField(
                key: const Key('composer-command-arg-field'),
                controller: _commandArgController,
                onChanged: (value) {
                  if (_syncingArg) return;
                  widget.draftController.setBuiltinActionArg(value);
                },
                style: TextStyle(fontSize: tokens.fontSm),
                decoration: InputDecoration(
                  hintText: builtinHint,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(tokens.radiusSm),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String? _builtinArgHint(String action, AppLocalizations l10n) {
    for (final command in kComposerBuiltinCommands) {
      if (command.action == action) return command.argHintFor(l10n);
    }
    return null;
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon),
      visualDensity: VisualDensity.compact,
      iconSize: 20,
    );
  }
}
