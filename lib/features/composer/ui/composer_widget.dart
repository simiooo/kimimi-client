import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../controller/composer_draft_controller.dart';
import '../data/attachment_pickers.dart';
import '../data/image_compressor.dart';
import '../data/mention_data_source.dart';
import '../domain/composer_models.dart';
import '../domain/draft_scope.dart';
import '../state/composer_draft_registry.dart';
import '../state/composer_providers.dart';
import 'composer_bar.dart';

/// 带草稿生命周期管理的输入框 Widget。
///
/// 按 [DraftScope] 通过 [ComposerDraftRegistry] acquire/release Controller：
/// - `initState` acquire 并触发加载；
/// - `didUpdateWidget` scope 变化时 flush/release 旧租约并 acquire 新租约；
/// - `dispose` flush + release（300ms 宽限期后由 Registry 销毁 doc）。
///
/// 数据库来源优先级：显式 `registry` > 显式 `database` > Riverpod
/// [composerDatabaseProvider] override。
class ComposerWidget extends ConsumerStatefulWidget {
  const ComposerWidget({
    super.key,
    required this.scope,
    this.database,
    this.registry,
    this.graceDuration = const Duration(milliseconds: 300),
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
    this.imageCompressor,
    this.imageEditorLauncher,
    this.onRetryUploadAttachment,
    this.onPreviewAttachment,
    this.onlineEditors = const <EditorPresence>[],
    this.onCursorSelectionChanged,
    this.allowPendingAttachmentSend = false,
    this.onSaveAndClose,
  });

  final DraftScope scope;
  final AppDatabase? database;
  final ComposerDraftRegistry? registry;
  final Duration graceDuration;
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
  final ComposerImageCompressor? imageCompressor;
  final ImageEditorLauncher? imageEditorLauncher;
  final ValueChanged<String>? onRetryUploadAttachment;
  final ValueChanged<ComposerAttachment>? onPreviewAttachment;
  final List<EditorPresence> onlineEditors;
  final void Function(int base, int extent)? onCursorSelectionChanged;
  final bool allowPendingAttachmentSend;
  final VoidCallback? onSaveAndClose;

  @override
  ConsumerState<ComposerWidget> createState() => _ComposerWidgetState();
}

class _ComposerWidgetState extends ConsumerState<ComposerWidget> {
  ComposerDraftRegistry? _ownedRegistry;
  late ComposerDraftRegistry _registry;
  late ComposerDraftController _controller;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _resolveRegistry();
    _controller = _registry.acquire(widget.scope);
  }

  void _resolveRegistry() {
    final explicit = widget.registry;
    if (explicit != null) {
      _registry = explicit;
      return;
    }
    final database = widget.database;
    if (database != null) {
      final owned = ComposerDraftRegistry(
        database: database,
        graceDuration: widget.graceDuration,
      );
      _ownedRegistry = owned;
      _registry = owned;
      return;
    }
    _registry = ref.read(composerDraftRegistryProvider);
  }

  @override
  void didUpdateWidget(covariant ComposerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope.tenantKey != widget.scope.tenantKey) {
      final previous = _controller;
      unawaited(previous.flush());
      _registry.release(oldWidget.scope);
      _controller = _registry.acquire(widget.scope);
      setState(() {});
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final controller = _controller;
    final scope = widget.scope;
    unawaited(controller.flush());
    _registry.release(scope);
    final owned = _ownedRegistry;
    if (owned != null) {
      owned.dispose();
      _ownedRegistry = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_disposed) return const SizedBox.shrink();
    return ComposerBar(
      draftController: _controller,
      onSubmit: widget.onSubmit,
      onBuiltinAction: widget.onBuiltinAction,
      onStop: widget.onStop,
      isSessionBusy: widget.isSessionBusy,
      currentModel: widget.currentModel,
      currentThinking: widget.currentThinking,
      models: widget.models,
      onModelThinkingChanged: widget.onModelThinkingChanged,
      mentionDataSource: widget.mentionDataSource,
      imagePicker: widget.imagePicker,
      filePicker: widget.filePicker,
      imageCompressor: widget.imageCompressor,
      imageEditorLauncher: widget.imageEditorLauncher,
      onRetryUploadAttachment: widget.onRetryUploadAttachment,
      onPreviewAttachment: widget.onPreviewAttachment,
      onlineEditors: widget.onlineEditors,
      onCursorSelectionChanged: widget.onCursorSelectionChanged,
      allowPendingAttachmentSend: widget.allowPendingAttachmentSend,
      onSaveAndClose: widget.onSaveAndClose,
    );
  }
}
