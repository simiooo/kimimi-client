import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:ulid/ulid.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimi_mascot_loader.dart';
import '../../../l10n/l10n.dart';
import '../controller/composer_draft_controller.dart';
import '../controller/mention_text_editing_controller.dart';
import '../data/attachment_limits.dart';
import '../data/attachment_pickers.dart';
import '../data/image_compressor.dart';
import '../data/mention_data_source.dart';
import '../data/pro_image_editor_launcher.dart';
import '../domain/composer_config_scope.dart';
import '../domain/composer_models.dart';
import '../domain/model_display_label.dart';
import 'attachment_detail_sheet.dart';
import 'attachment_preview_dialog.dart';
import 'attachment_strip.dart';
import 'command_panel.dart';
import 'mention_panel.dart';
import 'model_thinking_sheet.dart';

typedef WorkModeSelectHandler = Future<String?> Function(String mode);
typedef WorkModeSubmitHandler = Future<ComposerSubmitResult> Function(
  String mode,
  ComposerSubmitRequest request,
);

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
    this.armedWorkMode,
    this.onSelectWorkMode,
    this.onClearWorkMode,
    this.onSubmitWorkMode,
    this.onStop,
    this.isSessionBusy = false,
    this.currentModel,
    this.modelScopePickerEnabled = false,
    this.modelInitialScope = 'session',
    this.modelScopeValues,
    this.modelScopeHasOverride,
    this.modelScopeInheritedFrom,
    this.onClearModelScope,
    this.statusLabel,
    this.statusAnimated = false,
    this.currentThinking,
    this.models = const <ComposerModelOption>[],
    this.onModelThinkingChanged,
    this.mentionDataSource,
    this.imagePicker,
    this.filePicker,
    this.imageCompressor,
    this.imageEditorLauncher,
    this.onRetryUploadAttachment,
    this.onPreviewAttachment,
    this.onlineEditors = const <EditorPresence>[],
    this.onCursorSelectionChanged,
    this.allowPendingAttachmentSend = false,
    this.onSaveAndClose,
    this.contextIndicator,
  });

  final ComposerDraftController draftController;
  final PromptSubmitHandler onSubmit;
  final BuiltinActionSubmitHandler? onBuiltinAction;

  /// 已内联激活的工作模式（`goal` / `plan`），由工作台控制器持久化。
  final String? armedWorkMode;

  /// 选择 `goal` / `plan` 工作模式；返回非空字符串表示拒绝原因（用于轻提示）。
  final WorkModeSelectHandler? onSelectWorkMode;
  final ValueChanged<String?>? onClearWorkMode;
  final WorkModeSubmitHandler? onSubmitWorkMode;
  final VoidCallback? onStop;
  final bool isSessionBusy;
  final String? currentModel;
  final bool modelScopePickerEnabled;
  final String modelInitialScope;
  final Map<String, ModelThinkingSelection>? modelScopeValues;
  final Set<String>? modelScopeHasOverride;
  final Map<String, ComposerConfigScope?>? modelScopeInheritedFrom;
  final void Function(String scope)? onClearModelScope;
  final String? statusLabel;
  final bool statusAnimated;
  final String? currentThinking;
  final List<ComposerModelOption> models;
  final ValueChanged<ModelThinkingSelection>? onModelThinkingChanged;
  final MentionDataSource? mentionDataSource;
  final ImageSourcePicker? imagePicker;
  final FilePickerAdapter? filePicker;

  /// 图片上传前压缩器；默认使用 [FlutterImageCompressor]。
  final ComposerImageCompressor? imageCompressor;

  /// 图片编辑调起回调；默认使用 ProImageEditor。
  final ImageEditorLauncher? imageEditorLauncher;
  final ValueChanged<String>? onRetryUploadAttachment;
  final ValueChanged<ComposerAttachment>? onPreviewAttachment;
  final List<EditorPresence> onlineEditors;
  final void Function(int base, int extent)? onCursorSelectionChanged;
  final bool allowPendingAttachmentSend;
  final VoidCallback? onSaveAndClose;

  /// 输入框第一层右侧的上下文占用指示器（由会话工作台注入）。
  final Widget? contextIndicator;

  @override
  State<ComposerBar> createState() => ComposerBarState();
}

class ComposerBarState extends State<ComposerBar> with WidgetsBindingObserver {
  late MentionTextEditingController _textController;
  final FocusNode _focusNode = FocusNode();
  late TextEditingValue _lastValue;
  bool _syncingFromDraft = false;
  String? _localWorkMode;
  bool _immediateCommandRunning = false;

  bool _sending = false;
  String? _sendError;
  String? _retryPromptId;
  bool _preparingAttachments = false;
  final FlutterImageCompressor _defaultImageCompressor =
      FlutterImageCompressor();

  bool _panelOpen = false;
  int? _mentionTriggerOffset;
  int? _commandTriggerOffset;

  String? _selectedModel;
  String? _selectedThinking;

  @override
  void initState() {
    super.initState();
    _selectedModel =
        widget.draftController.selectedModel ?? widget.currentModel;
    _selectedThinking =
        widget.draftController.selectedThinking ?? widget.currentThinking;
    final draft = widget.draftController;
    _textController = MentionTextEditingController(
      text: draft.displayText,
      sourceMap: draft.sourceMap,
      remotePresences: widget.onlineEditors,
    );
    _lastValue = _textController.value;
    _textController.addListener(_handleTextControllerChanged);
    draft.addListener(_handleDraftChanged);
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
      _selectedModel = draft.selectedModel ?? widget.currentModel;
      _selectedThinking = draft.selectedThinking ?? widget.currentThinking;
      _localWorkMode = null;
      _sendError = null;
      _retryPromptId = null;
    } else {
      if (oldWidget.onlineEditors != widget.onlineEditors) {
        _textController.updateVisuals(remotePresences: widget.onlineEditors);
      }
      final draftModel = widget.draftController.selectedModel;
      if (draftModel != null && draftModel.isNotEmpty) {
        _selectedModel = draftModel;
      } else if (oldWidget.currentModel != widget.currentModel) {
        _selectedModel = widget.currentModel;
      }
      final draftThinking = widget.draftController.selectedThinking;
      if (draftThinking != null && draftThinking.isNotEmpty) {
        _selectedThinking = draftThinking;
      } else if (oldWidget.currentThinking != widget.currentThinking) {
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
    final draftModel = draft.selectedModel;
    if (draftModel != null && draftModel.isNotEmpty) {
      _selectedModel = draftModel;
    }
    final draftThinking = draft.selectedThinking;
    if (draftThinking != null && draftThinking.isNotEmpty) {
      _selectedThinking = draftThinking;
    }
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

  String? get _effectiveWorkMode =>
      widget.onSelectWorkMode != null ? widget.armedWorkMode : _localWorkMode;

  void _clearWorkModeLocal() {
    if (widget.onClearWorkMode != null) {
      widget.onClearWorkMode!(null);
    }
    if (_localWorkMode != null) {
      setState(() => _localWorkMode = null);
    }
  }

  void _dismissWorkMode() {
    _clearWorkModeLocal();
    _focusNode.requestFocus();
  }

  Future<void> _openCommandPanel({int? triggerOffset}) async {
    if (_panelOpen) return;
    _panelOpen = true;
    _commandTriggerOffset = triggerOffset;
    try {
      final selection = await showCommandPanel(
        context,
        dataSource: _mentionDataSource(),
        currentCommandState: widget.draftController.commandState,
        armedWorkMode: _effectiveWorkMode,
        stateListenable: widget.draftController,
        liveCommandState: () => widget.draftController.commandState,
        liveArmedWorkMode: () => _effectiveWorkMode,
      );
      if (!mounted) return;
      if (selection != null) {
        final draft = widget.draftController;
        final l10n = L10n.of(context);
        final trigger = _commandTriggerOffset;
        final builtin = selection.builtin;
        if (builtin != null) {
          _removeTriggerChar(trigger, '/');
          if (isImmediateBuiltinCommand(builtin.action)) {
            await _runImmediateBuiltin(builtin.action);
            return;
          }
          if (isWorkModeBuiltinCommand(builtin.action)) {
            if (_effectiveWorkMode != builtin.action) {
              final selectHandler = widget.onSelectWorkMode;
              if (selectHandler != null) {
                final notice = await selectHandler(builtin.action);
                if (!mounted) return;
                if (notice != null && notice.trim().isNotEmpty) {
                  _showCommandNotice(notice);
                  return;
                }
              } else {
                setState(() => _localWorkMode = builtin.action);
              }
            }
            if (draft.commandState.isBuiltinActionMode) {
              draft.clearCommandState();
            }
            _focusNode.requestFocus();
            return;
          }
          // compact 等带参命令与内联工作模式互斥：校验通过后原子切换，失败不动当前模式。
          final rejection = draft.rejectionForBuiltinAction(builtin.action);
          if (rejection != null) {
            _showCommandNotice(
              composerCommandRejectionMessage(
                l10n,
                rejection,
                attemptedBuiltinLabel: builtin.friendlyTitleFor(l10n),
              ),
            );
            return;
          }
          if (_effectiveWorkMode != null) {
            _clearWorkModeLocal();
          }
          draft.trySelectBuiltinAction(
            builtin.action,
            displayLabel: builtin.displayLabel,
            draftArg: '',
          );
          _focusNode.requestFocus();
        } else if (selection.skill != null) {
          final skill = selection.skill!;
          final rejection = draft.rejectionForSkill(
            name: skill.name,
            path: skill.path,
          );
          if (rejection != null) {
            _showCommandNotice(
              composerCommandRejectionMessage(
                l10n,
                rejection,
                attemptedSkillName: skill.name,
              ),
            );
            return;
          }
          final applied = draft.trySelectSkill(
            name: skill.name,
            path: skill.path,
            sourceKind: 'skill',
            args: '',
          );
          if (!applied) return;
          _removeTriggerChar(trigger, '/');
          _focusNode.requestFocus();
        }
      }
    } finally {
      _commandTriggerOffset = null;
      _panelOpen = false;
    }
  }

  Future<void> _runImmediateBuiltin(String action) async {
    if (_immediateCommandRunning || _sending) return;
    final handler = widget.onBuiltinAction;
    if (handler == null) {
      _showCommandNotice(L10n.current.compMissingBuiltinHandler);
      return;
    }
    final promptId = Ulid().toString();
    final snapshot = widget.draftController.snapshotForSend(promptId: promptId);
    final request = ComposerSubmitRequest(
      promptId: promptId,
      scope: widget.draftController.scope,
      wireText: '',
      displayText: '',
      content: const <Map<String, dynamic>>[],
      skills: null,
      commandAction: ComposerBuiltinAction(action: action, arg: ''),
      delivery: snapshot.delivery,
      clientYjsUpdate: '',
      attachments: const [],
      commandState: widget.draftController.commandState,
    );
    setState(() => _immediateCommandRunning = true);
    try {
      final result = await handler(action, '', request);
      if (!mounted) return;
      if (!result.isSuccess) {
        final message = result.errorMessage?.trim() ?? '';
        _showCommandNotice(
          message.isEmpty ? L10n.current.compSendFailedRetry : message,
        );
      }
    } catch (error) {
      if (mounted) _showCommandNotice(_describeError(error));
    } finally {
      if (mounted) setState(() => _immediateCommandRunning = false);
    }
  }

  KeyEventResult _handleComposerKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    if (_effectiveWorkMode == null) return KeyEventResult.ignored;
    final selection = _textController.selection;
    if (!selection.isValid ||
        !selection.isCollapsed ||
        selection.baseOffset != 0) {
      return KeyEventResult.ignored;
    }
    _dismissWorkMode();
    return KeyEventResult.handled;
  }

  void _showCommandNotice(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  int _currentCursorOffset() {
    final selection = _textController.selection;
    if (!selection.isValid) return widget.draftController.displayText.length;
    final base = selection.baseOffset;
    return base < 0
        ? widget.draftController.displayText.length
        : base.clamp(0, widget.draftController.displayText.length);
  }

  /// 供外层菜单调起的公开入口：添加附件。
  Future<void> openAddSheet() => _openAddSheet();

  /// 供外层菜单调起的公开入口：提及面板。
  Future<void> openMentionPicker() => _openMentionPanel();

  /// 供外层菜单调起的公开入口：命令面板。
  Future<void> openCommandPicker() => _openCommandPanel();

  Future<void> _openAddSheet() async {
    if (_preparingAttachments) return;
    _focusNode.unfocus();
    final tokens = KimiTokens.of(context);
    final source = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: tokens.bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (sheetContext) {
        final sheetTokens = KimiTokens.of(sheetContext);
        final sheetL10n = L10n.of(sheetContext);
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                key: const Key('composer-add-sheet-handle'),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: sheetTokens.textTertiary.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 8),
              _buildAddSheetItem(
                sheetContext,
                sheetTokens,
                key: const Key('composer-add-camera'),
                icon: Icons.camera_alt_outlined,
                label: sheetL10n.compAttachCamera,
                value: 'camera',
              ),
              _buildAddSheetItem(
                sheetContext,
                sheetTokens,
                key: const Key('composer-add-gallery'),
                icon: Icons.photo_library_outlined,
                label: sheetL10n.compAttachGallery,
                value: 'gallery',
              ),
              _buildAddSheetItem(
                sheetContext,
                sheetTokens,
                key: const Key('composer-add-file'),
                icon: Icons.attach_file_outlined,
                label: sheetL10n.compAttachFile,
                value: 'file',
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (!mounted || source == null) return;
    await _pickAndAddAttachments(source);
  }

  Widget _buildAddSheetItem(
    BuildContext sheetContext,
    KimiTokens tokens, {
    required Key key,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return ListTile(
      key: key,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      iconColor: tokens.textSecondary,
      textColor: tokens.textPrimary,
      leading: Icon(icon, size: 22),
      title: Text(
        label,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500),
      ),
      onTap: () => Navigator.of(sheetContext).pop(value),
    );
  }

  Future<void> _pickAndAddAttachments(String source) async {
    if (_preparingAttachments) return;
    _preparingAttachments = true;
    if (mounted) setState(() {});
    final temporaryFiles = <String>[];
    try {
      List<PickedAttachment> picked;
      try {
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
      } catch (error) {
        if (mounted) {
          _showAttachmentSnack(
            L10n.of(context).compAddAttachmentFailed(_describeError(error)),
          );
        }
        return;
      }
      if (!mounted || picked.isEmpty) return;

      final candidates = <AttachmentCandidate>[];
      for (final item in picked) {
        var exists = false;
        var size = 0;
        try {
          final file = File(item.path);
          exists = file.existsSync();
          if (exists) size = file.lengthSync();
        } catch (_) {
          exists = false;
        }
        candidates.add(
          AttachmentCandidate(
            path: item.path,
            name: item.name,
            mimeType: item.mimeType,
            sizeBytes: size,
            exists: exists,
          ),
        );
      }

      final evaluation = evaluateAttachmentBatch(
        candidates,
        existingAttachmentCount: widget.draftController.attachments.length,
      );
      final compressor = widget.imageCompressor ?? _defaultImageCompressor;
      final prepared = <PickedAttachment>[];
      for (final candidate in evaluation.accepted) {
        final index = candidates.indexOf(candidate);
        if (index < 0) continue;
        final item = picked[index];
        if (!candidate.isImage) {
          prepared.add(item);
          continue;
        }
        final originalName = (item.name?.trim().isNotEmpty ?? false)
            ? item.name!.trim()
            : p.basename(item.path);
        try {
          final compressed = await compressor.compressForUpload(
            item.path,
            fileName: originalName,
            mimeType: item.mimeType,
          );
          if (compressed == null || compressed.path.isEmpty) {
            prepared.add(item);
            continue;
          }
          temporaryFiles.add(compressed.path);
          prepared.add(
            PickedAttachment(
              path: compressed.path,
              name: replaceFileExtension(originalName, compressed.extension),
              mimeType: compressed.mimeType,
              compressed: compressed.compressed,
            ),
          );
        } catch (_) {
          prepared.add(item);
        }
      }
      if (!mounted) return;

      if (prepared.isNotEmpty) {
        try {
          await widget.draftController.addPickedAttachments(prepared);
        } catch (error) {
          if (mounted) {
            _showAttachmentSnack(
              L10n.of(context).compAddAttachmentFailed(_describeError(error)),
            );
          }
        }
      }
      if (!mounted) return;
      final messages = _attachmentLimitMessages(L10n.of(context), evaluation);
      if (messages.isNotEmpty) {
        _showAttachmentSnack(messages.join('\n'));
      }
    } finally {
      for (final path in temporaryFiles) {
        try {
          final file = File(path);
          if (file.existsSync()) file.deleteSync();
        } catch (_) {
          // 临时压缩文件清理失败不影响主流程。
        }
      }
      _preparingAttachments = false;
      if (mounted) setState(() {});
    }
  }

  List<String> _attachmentLimitMessages(
    AppLocalizations l10n,
    AttachmentBatchResult result,
  ) {
    final messages = <String>[];
    if (result.droppedForDraftLimit > 0) {
      messages.add(l10n.compAttachLimitTotal(kMaxDraftAttachments));
    }
    if (result.droppedForImageBatchLimit > 0) {
      messages.add(l10n.compAttachLimitImages(kMaxImageBatchCount));
    }
    void addTooLarge(List<String> names, int limitBytes) {
      if (names.isEmpty) return;
      final limit = '${limitBytes ~/ (1024 * 1024)} MB';
      if (names.length <= 2) {
        for (final name in names) {
          messages.add(l10n.compAttachTooLarge(name, limit));
        }
      } else {
        messages.add(l10n.compAttachTooLargeMany(names.length, limit));
      }
    }

    addTooLarge(result.tooLargeFileNames, kMaxAttachmentFileBytes);
    addTooLarge(result.tooLargeImageNames, kMaxRawImageBytes);
    if (result.emptyNames.isNotEmpty) {
      for (final name in result.emptyNames.take(2)) {
        messages.add(l10n.compAttachEmpty(name));
      }
      if (result.emptyNames.length > 2) {
        messages.add(l10n.compAttachUnreadable(result.emptyNames.length));
      }
    }
    if (result.missingNames.isNotEmpty) {
      messages.add(l10n.compAttachUnreadable(result.missingNames.length));
    }
    return messages;
  }

  void _showAttachmentSnack(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            key: const Key('composer-attach-snackbar-message'),
          ),
        ),
      );
  }

  Future<void> _openModelSheet() async {
    final result = await showModelThinkingSheet(
      context,
      models: widget.models,
      currentModel: _selectedModel ?? widget.currentModel,
      currentThinking: _selectedThinking ?? widget.currentThinking,
      enableScopePicker: widget.modelScopePickerEnabled,
      initialScope: widget.modelInitialScope,
      scopeValues: widget.modelScopeValues,
      scopeHasOverride: widget.modelScopeHasOverride,
      scopeInheritedFrom: widget.modelScopeInheritedFrom,
      onClearScope: widget.onClearModelScope,
    );
    if (!mounted || result == null) return;
    setState(() {
      _selectedModel = result.modelId;
      _selectedThinking = result.thinking;
    });
    unawaited(
      widget.draftController.setModelThinking(
        modelId: result.modelId,
        thinking: result.thinking,
      ),
    );
    widget.onModelThinkingChanged?.call(result);
  }

  Future<void> _openSendModeSheet() async {
    final current = widget.draftController.sendMode;
    final selected = await showModalBottomSheet<RunningSendMode>(
      context: context,
      useRootNavigator: true,
      backgroundColor: KimiTokens.of(context).bgElevated,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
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
    final draft = widget.draftController;
    if (attachment.isImage) {
      await showAttachmentPreviewDialog(
        context,
        attachments: draft.attachments,
        fileStore: draft.fileStore,
        initialIndex: index,
        onDelete: (attId) => draft.removeAttachment(attId),
        onEdit: (att) => _editAttachmentImage(att),
        onRestoreOriginal: (attId) => draft.restoreOriginalImage(attId),
        attachmentsResolver: () => draft.attachments,
      );
      return;
    }
    await showAttachmentDetailSheet(
      context,
      attachment: attachment,
      onDelete: (attId) => draft.removeAttachment(attId),
      onRetry: (attId) {
        final callback = widget.onRetryUploadAttachment;
        if (callback != null) {
          callback(attId);
        } else {
          unawaited(draft.retryAttachmentUpload(attId));
        }
      },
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
    if (_immediateCommandRunning) return false;
    if (_effectiveWorkMode != null) {
      return draft.displayText.trim().isNotEmpty && !_hasPendingAttachments;
    }
    final cmd = draft.commandState;
    if (isWorkModeBuiltinCommand(cmd.builtinAction ?? '')) {
      return draft.displayText.trim().isNotEmpty && !_hasPendingAttachments;
    }
    final hasContent =
        draft.wireText.trim().isNotEmpty ||
        draft.attachments.isNotEmpty ||
        cmd.isActive;
    return hasContent && !_hasPendingAttachments;
  }

  ComposerSubmitRequest _buildRequest(
    ComposerSnapshotForSend snapshot,
    String promptId, {
    String? builtinArgOverride,
  }) {
    final action = snapshot.isBuiltinAction
        ? ComposerBuiltinAction(
            action: snapshot.builtinAction!,
            arg: builtinArgOverride ?? snapshot.builtinActionArg ?? '',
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
    final workMode = _effectiveWorkMode;
    final builtinArgOverride = snapshot.isBuiltinAction
        ? (snapshot.displayText.trim().isNotEmpty
              ? snapshot.displayText.trim()
              : (snapshot.builtinActionArg ?? ''))
        : null;
    final request = _buildRequest(
      snapshot,
      promptId,
      builtinArgOverride: workMode == null ? builtinArgOverride : null,
    );

    // 同步闩锁：必须在第一个 await 之前置位，防同一帧连点。
    _sending = true;
    _sendError = null;
    if (mounted) setState(() {});
    try {
      ComposerSubmitResult result;
      if (workMode != null) {
        final workModeHandler = widget.onSubmitWorkMode;
        final builtinHandler = widget.onBuiltinAction;
        if (workModeHandler != null) {
          result = await workModeHandler(workMode, request);
        } else if (builtinHandler != null) {
          result = await builtinHandler(
            workMode,
            request.displayText.trim(),
            request,
          );
        } else {
          result = ComposerSubmitResult.failure(
            L10n.current.compMissingBuiltinHandler,
          );
        }
      } else if (request.commandAction != null) {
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
        if (workMode != null) {
          _clearWorkModeLocal();
        }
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
    final rawId = (_selectedModel ?? widget.currentModel ?? '').trim();
    if (rawId.isEmpty) return l10n.compSelectModel;
    final display = resolveModelDisplayLabel(
      modelId: rawId,
      models: widget.models,
    );
    final thinking =
        (_selectedThinking ?? widget.currentThinking)?.trim() ?? '';
    return thinking.isEmpty ? display : '$display · $thinking';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final draft = widget.draftController;
    final command = draft.commandState;
    final workMode = _effectiveWorkMode;
    final commandActive = command.isActive || workMode != null;
    final canSend = _canSendNow;
    final showStop = widget.isSessionBusy && widget.onStop != null && !canSend;

    return Container(
      key: const Key('composer-bar-container'),
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Container(
                decoration: ShapeDecoration(
                  color: tokens.bgElevated,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(32),
                  ),
                  shadows: kFloatingSoftShadow,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(32),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_sendError != null) _buildErrorBar(tokens),
                      if (draft.attachments.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: AttachmentStrip(
                                  attachments: draft.attachments,
                                  fileStore: draft.fileStore,
                                  onRemove: (attId) =>
                                      unawaited(draft.removeAttachment(attId)),
                                  onRetry: (attId) {
                                    final retryCallback =
                                        widget.onRetryUploadAttachment;
                                    if (retryCallback != null) {
                                      retryCallback(attId);
                                    } else {
                                      unawaited(
                                        draft.retryAttachmentUpload(attId),
                                      );
                                    }
                                  },
                                  onPreview: (attachment, index) => unawaited(
                                    _openPreview(attachment, index),
                                  ),
                                  onEditImage: (attachment) => unawaited(
                                    _editAttachmentImage(attachment),
                                  ),
                                  onRestoreOriginal: (attachment) => unawaited(
                                    draft.restoreOriginalImage(
                                      attachment.attId,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            if (commandActive) ...<Widget>[
                              _buildInlineCommandPrefix(
                                context,
                                tokens,
                                l10n,
                                command,
                                workMode,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Focus(
                                onKeyEvent: _handleComposerKeyEvent,
                                child: TextField(
                                  key: const Key('composer-text-field'),
                                  controller: _textController,
                                  focusNode: _focusNode,
                                  minLines: 3,
                                  maxLines: 8,
                                  textInputAction: TextInputAction.newline,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    height: 1.45,
                                    color: tokens.textPrimary,
                                  ),
                                  decoration: InputDecoration(
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    hintText: _composerHintText(
                                      l10n,
                                      command,
                                      workMode,
                                    ),
                                    hintStyle: TextStyle(
                                      color: tokens.textTertiary,
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                        child: Row(
                          children: <Widget>[
                            _ComposerAddButton(
                              key: const Key('composer-add-button'),
                              tooltip: l10n.compAddAttachmentTooltip,
                              loading: _preparingAttachments,
                              onTap: _openAddSheet,
                            ),
                            const SizedBox(width: 4),
                            if (widget.statusLabel != null &&
                                widget.statusLabel!.trim().isNotEmpty) ...[
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 152,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: tokens.bgMuted,
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (widget.statusAnimated) ...<Widget>[
                                        KimiLogoMascot(
                                          size: 16,
                                          animate:
                                              !MediaQuery.disableAnimationsOf(
                                                context,
                                              ),
                                        ),
                                        const SizedBox(width: 5),
                                      ],
                                      Flexible(
                                        child: Text(
                                          widget.statusLabel!.trim(),
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          key: const Key(
                                            'composer-inline-status',
                                          ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: InkWell(
                                  key: const Key('composer-model-pill'),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _openModelSheet,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      _modelPillLabel(l10n),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: tokens.textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (widget.contextIndicator != null)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: widget.contextIndicator!,
                              ),
                            const SizedBox(width: 8),
                            _buildPrimaryActionButton(
                              tokens,
                              l10n,
                              draft,
                              canSend,
                              showStop,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryActionButton(
    KimiTokens tokens,
    AppLocalizations l10n,
    ComposerDraftController draft,
    bool canSend,
    bool showStop,
  ) {
    if (showStop) {
      return IconButton(
        key: const Key('composer-stop-button'),
        tooltip: l10n.compStopTooltip,
        onPressed: widget.onStop,
        style: IconButton.styleFrom(
          backgroundColor: tokens.textPrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(42, 42),
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
        ),
        icon: const Icon(Icons.stop_rounded, size: 20),
      );
    }
    return IconButton(
      key: const Key('composer-send-button'),
      tooltip: widget.isSessionBusy
          ? (draft.sendMode == RunningSendMode.queue
                ? l10n.compSendQueueTooltip
                : l10n.compSendSteerTooltip)
          : l10n.compSendTooltip,
      onPressed: (!canSend || _sending) ? null : () => _handleSend(),
      onLongPress: (!canSend || _sending) ? null : _openSendModeSheet,
      style: IconButton.styleFrom(
        backgroundColor: tokens.brand,
        foregroundColor: Colors.white,
        disabledBackgroundColor: tokens.brand.withValues(alpha: 0.35),
        disabledForegroundColor: Colors.white70,
        minimumSize: const Size(42, 42),
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
      ),
      icon: _sending
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.arrow_upward_rounded, size: 21),
    );
  }

  Widget _buildErrorBar(KimiTokens tokens) {
    return Padding(
      key: const Key('composer-send-error'),
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.error_outline, size: 16, color: tokens.danger),
          ),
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

  String _composerHintText(
    AppLocalizations l10n,
    ComposerCommandState command,
    String? workMode,
  ) {
    if (workMode == 'goal') return l10n.compGoalPlaceholder;
    if (workMode == 'plan') return l10n.compPlanPlaceholder;
    if (command.isBuiltinActionMode) {
      final action = command.builtinAction!;
      if (action == 'goal') return l10n.compGoalPlaceholder;
      if (action == 'plan') return l10n.compPlanPlaceholder;
      final hint = _builtinArgHint(action, l10n);
      if (hint != null && hint.trim().isNotEmpty) return hint;
    }
    return l10n.compInputHint;
  }

  Widget _buildInlineCommandPrefix(
    BuildContext context,
    KimiTokens tokens,
    AppLocalizations l10n,
    ComposerCommandState command,
    String? workMode,
  ) {
    final maxPrefixWidth = math.min(
      232.0,
      math.max(160.0, MediaQuery.sizeOf(context).width * 0.52),
    );
    final skills = command.selectedSkills;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxPrefixWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (workMode != null || command.isBuiltinActionMode)
              _buildBuiltinInlineBadge(tokens, l10n, command, workMode),
            if (skills.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: workMode != null ? 4 : 0),
                child: _buildSkillsInlineWrap(tokens, l10n, skills),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBuiltinInlineBadge(
    KimiTokens tokens,
    AppLocalizations l10n,
    ComposerCommandState command,
    String? workMode,
  ) {
    final action = workMode ?? command.builtinAction!;
    ComposerBuiltinCommand? known;
    for (final item in kComposerBuiltinCommands) {
      if (item.action == action) {
        known = item;
        break;
      }
    }
    final label = known != null
        ? known.badgeLabelFor(l10n)
        : command.displayLabel.replaceFirst(RegExp(r'^/+'), '');
    final onRemove = workMode != null
        ? _dismissWorkMode
        : () {
            widget.draftController.clearCommandState();
            _focusNode.requestFocus();
          };
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Icon(
          composerCommandIcon(action),
          key: const Key('composer-command-icon'),
          size: 17,
          color: tokens.textPrimary,
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            key: const Key('composer-command-chip'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 2),
        Tooltip(
          message: workMode != null
              ? l10n.compWorkModeDismiss
              : l10n.commonClose,
          child: InkWell(
            key: const Key('composer-command-clear'),
            onTap: onRemove,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.close, size: 15, color: tokens.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSkillsInlineWrap(
    KimiTokens tokens,
    AppLocalizations l10n,
    List<ComposerSkillItem> skills,
  ) {
    return Wrap(
      key: const Key('composer-command-chips'),
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final skill in skills)
          Tooltip(
            message: l10n.compCommandRemoveSkill(skill.name),
            child: InkWell(
              key: Key('composer-skill-chip-${skill.name}'),
              onTap: () {
                widget.draftController.removeSkill(skill.name);
                _focusNode.requestFocus();
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Icon(Icons.bolt, size: 14, color: tokens.textSecondary),
                    const SizedBox(width: 2),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Text(
                        skill.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.close, size: 13, color: tokens.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        if (skills.isNotEmpty)
          Tooltip(
            message: l10n.commonClose,
            child: InkWell(
              key: const Key('composer-command-clear'),
              onTap: () {
                widget.draftController.clearCommandState();
                _focusNode.requestFocus();
              },
              customBorder: const CircleBorder(),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.close, size: 15, color: tokens.textSecondary),
              ),
            ),
          ),
      ],
    );
  }

  String? _builtinArgHint(String action, AppLocalizations l10n) {
    for (final command in kComposerBuiltinCommands) {
      if (command.action == action) return command.argHintFor(l10n);
    }
    return null;
  }
}

class _ComposerAddButton extends StatelessWidget {
  const _ComposerAddButton({
    super.key,
    required this.tooltip,
    required this.loading,
    required this.onTap,
  });

  final String tooltip;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.bgSurface,
        shape: const CircleBorder(side: BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: tokens.textSecondary,
                      ),
                    )
                  : Icon(Icons.add, size: 21, color: tokens.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
