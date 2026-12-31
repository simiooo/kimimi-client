import 'dart:convert';

import 'package:kimi_protocol/kimi_protocol.dart';

import '../../../core/db/database.dart';
import '../../../l10n/l10n.dart';
import 'draft_scope.dart';

export '../../../core/db/daos.dart' show AttachmentUploadStates, DraftModes;

const Object _unset = Object();

/// 附件在 `attachments` Y.Map 中共享 JSON 的 kind 取值。
abstract final class ComposerAttachmentKinds {
  static const String image = 'image';
  static const String video = 'video';
  static const String file = 'file';
}

/// 输入框中的一个附件（共享元数据 + 本机私有状态拼装后的视图模型）。
class ComposerAttachment {
  const ComposerAttachment({
    required this.attId,
    required this.kind,
    required this.name,
    this.customName,
    required this.mimeType,
    required this.size,
    this.width,
    this.height,
    this.sourcePathOnHost,
    this.upstreamFileId,
    required this.originalLocalPath,
    this.editedLocalPath,
    this.thumbLocalPath,
    required this.clientFileId,
    required this.uploadState,
    this.uploadProgress,
    this.errorMessage,
    this.hasLocalRow = true,
  });

  final String attId;
  final String kind;
  final String name;
  final String? customName;
  final String mimeType;
  final int size;
  final int? width;
  final int? height;
  final String? sourcePathOnHost;
  final String? upstreamFileId;

  /// 相对 ApplicationSupportDirectory 的原始母本路径。
  final String originalLocalPath;

  /// 图片编辑后的另存路径（母本永远不覆盖）。
  final String? editedLocalPath;
  final String? thumbLocalPath;

  /// 上传幂等键，重启重传保持不变。
  final String clientFileId;

  /// `local_only` / `uploading` / `ready_upstream` / `failed` / `missing_local`。
  final String uploadState;

  /// 仅内存进度（0..1），不进数据库。
  final double? uploadProgress;
  final String? errorMessage;

  /// 是否存在本机 `draft_attachment_files` 行（他人共享附件可能没有）。
  final bool hasLocalRow;

  bool get isImage => kind == ComposerAttachmentKinds.image;
  bool get isVideo => kind == ComposerAttachmentKinds.video;

  String get displayName {
    final custom = customName?.trim() ?? '';
    return custom.isEmpty ? name : custom;
  }

  String get effectiveLocalRelPath {
    final edited = editedLocalPath;
    if (edited != null && edited.isNotEmpty) return edited;
    return originalLocalPath;
  }

  bool get hasEditedImage =>
      editedLocalPath != null && editedLocalPath!.isNotEmpty;

  bool get isUploading => uploadState == AttachmentUploadStates.uploading;
  bool get hasUploadError => uploadState == AttachmentUploadStates.failed;
  bool get isMissingLocal => uploadState == AttachmentUploadStates.missingLocal;
  bool get isLocalOnly => uploadState == AttachmentUploadStates.localOnly;

  bool get hasHostSourcePath =>
      sourcePathOnHost != null && sourcePathOnHost!.trim().isNotEmpty;

  bool get isReadyForSend =>
      uploadState == AttachmentUploadStates.readyUpstream ||
      hasHostSourcePath ||
      (upstreamFileId != null && upstreamFileId!.trim().isNotEmpty);

  /// 写入共享 `attachments` Y.Map 的跨设备 JSON（严格对齐 Gateway
  /// `AttachmentMeta` 字段名；设备私有路径/进度绝不进共享文档）。
  Map<String, dynamic> toSharedMetadataJson() {
    return <String, dynamic>{
      'attId': attId,
      'kind': kind,
      if (mimeType.isNotEmpty) 'mime_type': mimeType,
      if (size > 0) 'size': size,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (name.isNotEmpty) 'name': name,
      if (customName != null && customName!.isNotEmpty)
        'custom_name': customName,
      if (sourcePathOnHost != null && sourcePathOnHost!.isNotEmpty)
        'source_path_on_host': sourcePathOnHost,
      if (upstreamFileId != null && upstreamFileId!.isNotEmpty)
        'upstream_file_id': upstreamFileId,
    };
  }

  String toSharedMetadataString() => jsonEncode(toSharedMetadataJson());

  ComposerAttachment copyWith({
    String? attId,
    String? kind,
    String? name,
    Object? customName = _unset,
    String? mimeType,
    int? size,
    Object? width = _unset,
    Object? height = _unset,
    Object? sourcePathOnHost = _unset,
    Object? upstreamFileId = _unset,
    String? originalLocalPath,
    Object? editedLocalPath = _unset,
    Object? thumbLocalPath = _unset,
    String? clientFileId,
    String? uploadState,
    Object? uploadProgress = _unset,
    Object? errorMessage = _unset,
    bool? hasLocalRow,
  }) {
    return ComposerAttachment(
      attId: attId ?? this.attId,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      customName: identical(customName, _unset)
          ? this.customName
          : customName as String?,
      mimeType: mimeType ?? this.mimeType,
      size: size ?? this.size,
      width: identical(width, _unset) ? this.width : width as int?,
      height: identical(height, _unset) ? this.height : height as int?,
      sourcePathOnHost: identical(sourcePathOnHost, _unset)
          ? this.sourcePathOnHost
          : sourcePathOnHost as String?,
      upstreamFileId: identical(upstreamFileId, _unset)
          ? this.upstreamFileId
          : upstreamFileId as String?,
      originalLocalPath: originalLocalPath ?? this.originalLocalPath,
      editedLocalPath: identical(editedLocalPath, _unset)
          ? this.editedLocalPath
          : editedLocalPath as String?,
      thumbLocalPath: identical(thumbLocalPath, _unset)
          ? this.thumbLocalPath
          : thumbLocalPath as String?,
      clientFileId: clientFileId ?? this.clientFileId,
      uploadState: uploadState ?? this.uploadState,
      uploadProgress: identical(uploadProgress, _unset)
          ? this.uploadProgress
          : uploadProgress as double?,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      hasLocalRow: hasLocalRow ?? this.hasLocalRow,
    );
  }

  /// 从共享 JSON 构造没有本机行时的远端附件视图。
  factory ComposerAttachment.fromSharedJson(
    String attId,
    Map<String, dynamic> json, {
    String? localRelPath,
  }) {
    final upstream = _stringOrNull(json['upstream_file_id']);
    final kind = _stringOrNull(json['kind']) ?? ComposerAttachmentKinds.file;
    return ComposerAttachment(
      attId: attId,
      kind: kind,
      name: _stringOrNull(json['name']) ?? attId,
      customName: _stringOrNull(json['custom_name']),
      mimeType: _stringOrNull(json['mime_type']) ?? '',
      size: _intOrNull(json['size']) ?? 0,
      width: _intOrNull(json['width']),
      height: _intOrNull(json['height']),
      sourcePathOnHost: _stringOrNull(json['source_path_on_host']),
      upstreamFileId: upstream,
      originalLocalPath: localRelPath ?? '',
      clientFileId: attId,
      uploadState: localRelPath != null && localRelPath.isNotEmpty
          ? AttachmentUploadStates.localOnly
          : (upstream != null && upstream.isNotEmpty
                ? AttachmentUploadStates.readyUpstream
                : AttachmentUploadStates.localOnly),
      hasLocalRow: localRelPath != null && localRelPath.isNotEmpty,
    );
  }

  factory ComposerAttachment.fromRow(
    DraftAttachmentFileRow row, {
    Map<String, dynamic>? sharedJson,
    double? uploadProgress,
    String? errorMessage,
  }) {
    final shared = sharedJson ?? const <String, dynamic>{};
    final upstream =
        _stringOrNull(shared['upstream_file_id']) ?? row.upstreamFileId;
    return ComposerAttachment(
      attId: row.attId,
      kind: row.kind,
      name: row.name,
      customName: row.customName,
      mimeType: row.mimeType,
      size: row.size,
      width: row.width,
      height: row.height,
      sourcePathOnHost: _stringOrNull(shared['source_path_on_host']),
      upstreamFileId: upstream,
      originalLocalPath: row.originalLocalPath,
      editedLocalPath: row.editedLocalPath,
      thumbLocalPath: row.thumbLocalPath,
      clientFileId: row.clientFileId,
      uploadState: row.uploadState,
      uploadProgress: uploadProgress,
      errorMessage: errorMessage,
    );
  }
}

String? _stringOrNull(Object? raw) {
  if (raw is String) return raw;
  return raw?.toString();
}

int? _intOrNull(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw);
  return null;
}

/// `command_state.selected_skills` 单项（对齐 Gateway `SkillItem`）。
class ComposerSkillItem {
  const ComposerSkillItem({
    required this.name,
    this.path,
    this.sourceKind,
    this.args,
    this.skillPathRef,
  });

  final String name;
  final String? path;
  final String? sourceKind;
  final String? args;
  final String? skillPathRef;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      if (path != null && path!.isNotEmpty) 'path': path,
      if (sourceKind != null && sourceKind!.isNotEmpty)
        'sourceKind': sourceKind,
      if (args != null && args!.isNotEmpty) 'args': args,
      if (skillPathRef != null && skillPathRef!.isNotEmpty)
        'skill_path_ref': skillPathRef,
    };
  }

  /// 发给上游/SendPromptInput.skills 的精简形态 `{name, path?, args?}`。
  Map<String, dynamic> toUpstreamSkillJson() {
    return <String, dynamic>{
      'name': name,
      if (path != null && path!.isNotEmpty) 'path': path,
      if (args != null && args!.isNotEmpty) 'args': args,
    };
  }

  factory ComposerSkillItem.fromJson(Map<String, dynamic> json) {
    return ComposerSkillItem(
      name: _stringOrNull(json['name']) ?? '',
      path: _stringOrNull(json['path']),
      sourceKind: _stringOrNull(json['sourceKind']),
      args: _stringOrNull(json['args']),
      skillPathRef: _stringOrNull(json['skill_path_ref']),
    );
  }

  ComposerSkillItem copyWith({String? args, String? path}) {
    return ComposerSkillItem(
      name: name,
      path: path ?? this.path,
      sourceKind: sourceKind,
      args: args ?? this.args,
      skillPathRef: skillPathRef,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ComposerSkillItem &&
        other.name == name &&
        other.path == path &&
        other.sourceKind == sourceKind &&
        other.args == args &&
        other.skillPathRef == skillPathRef;
  }

  @override
  int get hashCode => Object.hash(name, path, sourceKind, args, skillPathRef);
}

/// `command_state` Y.Map 的结构化投影。
abstract final class ComposerCommandModes {
  static const String normal = 'normal';
  static const String skill = 'skill';
  static const String builtinAction = 'builtin_action';
}

/// `command_state` Y.Map 的键名（严格对齐 Gateway `doc_types.go`）。
abstract final class ComposerCommandStateKeys {
  static const String mode = 'mode';
  static const String selectedSkills = 'selected_skills';
  static const String commandDisplayLabel = 'command_display_label';
  static const String activeBuiltinAction = 'active_builtin_action';
}

class ComposerCommandState {
  const ComposerCommandState({
    this.mode = ComposerCommandModes.normal,
    this.selectedSkills = const <ComposerSkillItem>[],
    this.commandDisplayLabel,
    this.builtinAction,
    this.builtinActionDraftArg,
  });

  static const ComposerCommandState empty = ComposerCommandState();

  final String mode;
  final List<ComposerSkillItem> selectedSkills;
  final String? commandDisplayLabel;
  final String? builtinAction;
  final String? builtinActionDraftArg;

  bool get hasSelectedSkills => selectedSkills.isNotEmpty;

  bool get isSkillMode =>
      mode == ComposerCommandModes.skill || selectedSkills.isNotEmpty;

  bool get isBuiltinActionMode =>
      mode == ComposerCommandModes.builtinAction &&
      builtinAction != null &&
      builtinAction!.trim().isNotEmpty;

  bool get isActive =>
      isSkillMode ||
      isBuiltinActionMode ||
      (commandDisplayLabel != null && commandDisplayLabel!.trim().isNotEmpty);

  String get displayLabel {
    final label = commandDisplayLabel?.trim() ?? '';
    if (label.isNotEmpty) return label;
    if (isBuiltinActionMode) return '/${builtinAction!}';
    final first = selectedSkills.isEmpty ? null : selectedSkills.first.name;
    return first == null ? '' : '/skill:$first';
  }

  /// 从 `command_state` Y.Map 的全部字符串值解析。
  factory ComposerCommandState.fromYMapValues(Map<String, String> values) {
    final rawMode = (values[ComposerCommandStateKeys.mode] ?? '').trim();
    final skills = <ComposerSkillItem>[];
    final rawSkills = values[ComposerCommandStateKeys.selectedSkills];
    if (rawSkills != null && rawSkills.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSkills);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final map = item.map(
                (key, value) => MapEntry(key.toString(), value),
              );
              final skill = ComposerSkillItem.fromJson(map);
              if (skill.name.trim().isNotEmpty) skills.add(skill);
            }
          }
        }
      } catch (_) {
        // 畸形 JSON 忽略，按无技能处理。
      }
    }
    String? action;
    String? draftArg;
    final rawAction = values[ComposerCommandStateKeys.activeBuiltinAction];
    if (rawAction != null && rawAction.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAction);
        if (decoded is Map) {
          action = _stringOrNull(decoded['action']);
          draftArg = _stringOrNull(decoded['draft_arg']);
        }
      } catch (_) {
        // 畸形 JSON 忽略。
      }
    }
    var mode = rawMode.isEmpty ? ComposerCommandModes.normal : rawMode;
    if (mode == ComposerCommandModes.builtinAction &&
        (action == null || action.trim().isEmpty)) {
      mode = skills.isEmpty
          ? ComposerCommandModes.normal
          : ComposerCommandModes.skill;
    }
    if (mode == ComposerCommandModes.normal && skills.isNotEmpty) {
      mode = ComposerCommandModes.skill;
    }
    return ComposerCommandState(
      mode: mode,
      selectedSkills: List<ComposerSkillItem>.unmodifiable(skills),
      commandDisplayLabel: values[ComposerCommandStateKeys.commandDisplayLabel],
      builtinAction: action,
      builtinActionDraftArg: draftArg,
    );
  }

  String? get selectedSkillsJson => selectedSkills.isEmpty
      ? '[]'
      : jsonEncode(selectedSkills.map((skill) => skill.toJson()).toList());

  String? get activeBuiltinActionJson {
    if (builtinAction == null || builtinAction!.trim().isEmpty) return null;
    return jsonEncode(<String, dynamic>{
      'action': builtinAction,
      if (builtinActionDraftArg != null && builtinActionDraftArg!.isNotEmpty)
        'draft_arg': builtinActionDraftArg,
    });
  }
}

/// 内置 slash 命令定义（对齐 PLAN §7.5 与 Gateway builtin_action 约定）。
class ComposerBuiltinCommand {
  const ComposerBuiltinCommand({
    required this.command,
    required this.action,
    required this.title,
    this.description = '',
    this.argHint,
    this.isBuiltinAction = true,
  });

  /// 斜杠命令名（不含 `/`），如 `compact`。
  final String command;

  /// `command_state.active_builtin_action.action`，如 `compact`。
  final String action;
  final String title;
  final String description;
  final String? argHint;
  final bool isBuiltinAction;

  String get displayLabel => '/$command';

  /// 输入框内联前缀徽章短标签（对齐官方「目标 / 计划」短标签，不带 `/` 与代码样式）。
  String badgeLabelFor(AppLocalizations l10n) {
    switch (action) {
      case 'goal':
        return l10n.compWorkModeGoalLabel;
      case 'plan':
        return l10n.compWorkModePlanLabel;
      case 'compact':
        return l10n.compCmdCompactTitle;
      default:
        return friendlyTitleFor(l10n).replaceFirst(RegExp(r'^/+'), '');
    }
  }

  String friendlyTitleFor(AppLocalizations l10n) {
    switch (action) {
      case 'compact':
        return l10n.compCmdCompactTitle;
      case 'goal':
        return l10n.compCmdGoalTitle;
      case 'plan':
        return l10n.compCmdPlanTitle;
      case 'swarm':
        return l10n.compCmdSwarmTitle;
      case 'undo':
        return l10n.compCmdUndoTitle;
      case 'fork':
        return l10n.compCmdForkTitle;
      case 'reload':
        return l10n.compCmdReloadTitle;
      default:
        return title;
    }
  }

  String descriptionFor(AppLocalizations l10n) {
    switch (action) {
      case 'compact':
        return l10n.compCmdCompactDesc;
      case 'goal':
        return l10n.compCmdGoalDesc;
      case 'plan':
        return l10n.compCmdPlanDesc;
      case 'swarm':
        return l10n.compCmdSwarmDesc;
      case 'undo':
        return l10n.compCmdUndoDesc;
      case 'fork':
        return l10n.compCmdForkDesc;
      case 'reload':
        return l10n.compCmdReloadDesc;
      default:
        return description;
    }
  }

  String? argHintFor(AppLocalizations l10n) {
    switch (action) {
      case 'compact':
        return l10n.compCmdCompactArgHint;
      case 'goal':
        return l10n.compCmdGoalArgHint;
      default:
        return argHint;
    }
  }
}

/// 内置命令与技能并存时的互斥拒绝原因（协议 `command_state` 为单槽）。
enum ComposerCommandRejection {
  /// 已激活另一个内置命令。
  builtinConflict,

  /// 已选技能时不能再选内置命令。
  builtinBlockedBySkills,

  /// 已选内置命令时不能再选技能。
  skillBlockedByBuiltin,

  /// 同名同路径技能已存在。
  skillDuplicate,
}

/// 判定选择内置命令 [action] 是否与当前 `command_state` 冲突。
///
/// 同一内置命令重复选择视为幂等（不冲突）；另一个内置命令或已选技能均互斥。
ComposerCommandRejection? builtinCommandRejection({
  required ComposerCommandState current,
  required String action,
}) {
  final normalized = action.trim();
  if (normalized.isEmpty) {
    return ComposerCommandRejection.builtinConflict;
  }
  if (current.isBuiltinActionMode) {
    if (current.builtinAction == normalized) return null;
    return ComposerCommandRejection.builtinConflict;
  }
  if (current.hasSelectedSkills) {
    return ComposerCommandRejection.builtinBlockedBySkills;
  }
  return null;
}

/// 判定选择技能 [name]/[path] 是否与当前 `command_state` 冲突。
///
/// 技能之间不互斥（可多技能并存）；重复选择同名同路径技能视为已添加。
ComposerCommandRejection? skillSelectionRejection({
  required ComposerCommandState current,
  required String name,
  String? path,
}) {
  if (current.isBuiltinActionMode) {
    return ComposerCommandRejection.skillBlockedByBuiltin;
  }
  final alreadySelected = current.selectedSkills.any(
    (skill) => skill.name == name && skill.path == path,
  );
  if (alreadySelected) {
    return ComposerCommandRejection.skillDuplicate;
  }
  return null;
}

/// 把互斥拒绝原因转换为用户可见的自然语言提示。
String composerCommandRejectionMessage(
  AppLocalizations l10n,
  ComposerCommandRejection rejection, {
  String? attemptedBuiltinLabel,
  String? attemptedSkillName,
}) {
  switch (rejection) {
    case ComposerCommandRejection.builtinConflict:
      return l10n.compCommandMutexBuiltin(
        attemptedBuiltinLabel ?? l10n.compBuiltinCommandsTitle,
      );
    case ComposerCommandRejection.builtinBlockedBySkills:
      return l10n.compCommandMutexBuiltinWhenSkills;
    case ComposerCommandRejection.skillBlockedByBuiltin:
      return l10n.compCommandMutexSkillWhenBuiltin;
    case ComposerCommandRejection.skillDuplicate:
      return l10n.compCommandSkillAlreadyAdded(attemptedSkillName ?? '');
  }
}

/// 客户端内置命令表：全部走 GUI/专用回调而非把斜杠文本直接发给模型。
const List<ComposerBuiltinCommand>
kComposerBuiltinCommands = <ComposerBuiltinCommand>[
  ComposerBuiltinCommand(
    command: 'compact',
    action: 'compact',
    title: '/compact',
  ),
  ComposerBuiltinCommand(command: 'goal', action: 'goal', title: '/goal'),
  ComposerBuiltinCommand(command: 'plan', action: 'plan', title: '/plan'),
  ComposerBuiltinCommand(command: 'swarm', action: 'swarm', title: '/swarm'),
  ComposerBuiltinCommand(command: 'undo', action: 'undo', title: '/undo'),
  ComposerBuiltinCommand(command: 'fork', action: 'fork', title: '/fork'),
  ComposerBuiltinCommand(command: 'reload', action: 'reload', title: '/reload'),
];

/// Mention 面板候选（文件 / 文件夹 / 技能 / 会话）。
class MentionCandidate {
  const MentionCandidate({
    required this.kind,
    required this.name,
    required this.path,
    this.description,
    this.mentionKind,
    this.pathForLink,
  });

  /// `file` / `folder` / `skill` / `session`。
  final String kind;
  final String name;

  /// 文件路径 / 技能标识 / sessionId。
  final String path;
  final String? description;

  /// 显式覆盖 mentionKind；缺省由 [kind] 推导。
  final MentionKind? mentionKind;

  /// 写入链接的 path 字段覆盖（技能 mention 用 `path` query）。
  final String? pathForLink;

  MentionKind get resolvedMentionKind {
    final explicit = mentionKind;
    if (explicit != null) return explicit;
    switch (kind) {
      case 'folder':
        return MentionKind.folder;
      case 'skill':
        return MentionKind.skill;
      case 'session':
        return MentionKind.session;
      case 'plugin':
        return MentionKind.plugin;
      default:
        return MentionKind.file;
    }
  }

  /// 编码为 `kimi_protocol` wire 链接（`[label](href)`）。
  String toWireLink() {
    final resolved = resolvedMentionKind;
    final String href;
    switch (resolved) {
      case MentionKind.skill:
        href = buildMentionHref(
          MentionKind.skill,
          name,
          path: pathForLink ?? path,
        );
      case MentionKind.session:
        href = buildMentionHref(MentionKind.session, path);
      case MentionKind.plugin:
        href = buildMentionHref(MentionKind.plugin, path);
      case MentionKind.file:
      case MentionKind.folder:
        href = buildMentionHref(resolved, pathForLink ?? path);
    }
    return encodeMentionLink(name, href);
  }
}

/// 模型与思考等级选择项。
class ComposerModelOption {
  const ComposerModelOption({
    required this.modelId,
    this.label,
    this.provider,
    this.thinkingLevels = const <String>['off', 'low', 'medium', 'high'],
  });

  final String modelId;
  final String? label;
  final String? provider;
  final List<String> thinkingLevels;

  String get displayLabel {
    final explicit = label?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final parts = modelId.split('/');
    return parts.isEmpty ? modelId : parts.last;
  }

  String get providerLabel {
    final explicit = provider?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final slash = modelId.indexOf('/');
    if (slash <= 0) return '';
    return modelId.substring(0, slash).trim();
  }
}

class ModelThinkingSelection {
  const ModelThinkingSelection({
    required this.modelId,
    required this.thinking,
    this.scope = 'session',
  });

  final String modelId;
  final String thinking;

  /// 四级配置作用域键（session / project / host / global）。
  final String scope;
}

/// 在线协作者光标/状态（由 Awareness 层注入）。
class EditorPresence {
  const EditorPresence({
    required this.userId,
    required this.name,
    required this.colorValue,
    this.isTyping = false,
    this.selectionStart = 0,
    this.selectionEnd = 0,
    this.isOnline = true,
  });

  final String userId;
  final String name;

  /// ARGB 颜色值（如 `0xFF1783FF`）。
  final int colorValue;
  final bool isTyping;
  final int selectionStart;
  final int selectionEnd;
  final bool isOnline;
}

/// 发送前快照中的附件条目。
class ComposerSendAttachment {
  const ComposerSendAttachment({
    required this.attId,
    required this.kind,
    required this.name,
    required this.mimeType,
    required this.size,
    this.width,
    this.height,
    this.sourcePathOnHost,
    this.upstreamFileId,
    this.uploadState,
    this.effectiveLocalRelPath,
    required this.sharedMetadata,
  });

  final String attId;
  final String kind;
  final String name;
  final String mimeType;
  final int size;
  final int? width;
  final int? height;
  final String? sourcePathOnHost;
  final String? upstreamFileId;
  final String? uploadState;
  final String? effectiveLocalRelPath;
  final Map<String, dynamic> sharedMetadata;

  bool get isReadyForSend =>
      (uploadState == AttachmentUploadStates.readyUpstream) ||
      (sourcePathOnHost != null && sourcePathOnHost!.trim().isNotEmpty) ||
      (upstreamFileId != null && upstreamFileId!.trim().isNotEmpty);

  /// 构造 `SendPromptInput.content` 块（对齐 Gateway `BuildUpstreamBody`）。
  Map<String, dynamic>? toContentBlock() {
    if (sourcePathOnHost != null && sourcePathOnHost!.trim().isNotEmpty) {
      return <String, dynamic>{'type': 'file', 'path': sourcePathOnHost};
    }
    final fileId = upstreamFileId?.trim() ?? '';
    if (fileId.isEmpty) return null;
    if (kind == ComposerAttachmentKinds.image) {
      return <String, dynamic>{
        'type': 'image',
        'source': <String, dynamic>{'kind': 'file', 'file_id': fileId},
      };
    }
    return <String, dynamic>{'type': 'file', 'file_id': fileId, 'name': name};
  }
}

/// 发送前可冻结的草稿快照。
class ComposerSnapshotForSend {
  const ComposerSnapshotForSend({
    required this.wireText,
    required this.displayText,
    required this.attachments,
    required this.skills,
    required this.commandState,
    required this.delivery,
    required this.draftMode,
    required this.content,
    required this.skillsJson,
    required this.builtinAction,
    required this.builtinActionArg,
    required this.fullUpdateBytes,
    required this.fullUpdateBase64,
    required this.hasPendingAttachments,
  });

  final String wireText;
  final String displayText;
  final List<ComposerSendAttachment> attachments;
  final List<ComposerSkillItem> skills;
  final ComposerCommandState commandState;
  final RunningSendMode delivery;
  final String draftMode;
  final List<Map<String, dynamic>> content;
  final List<Map<String, dynamic>> skillsJson;
  final String? builtinAction;
  final String? builtinActionArg;
  final List<int> fullUpdateBytes;
  final String fullUpdateBase64;
  final bool hasPendingAttachments;

  bool get isBuiltinAction =>
      builtinAction != null && builtinAction!.isNotEmpty;

  bool get hasSendableContent =>
      wireText.trim().isNotEmpty ||
      attachments.isNotEmpty ||
      skillsJson.isNotEmpty ||
      isBuiltinAction;

  /// 默认发送条件：有内容且附件已就绪。
  bool get canSend => hasSendableContent && !hasPendingAttachments;
}

/// 内置命令动作（`/compact` → `compact` 等）。
class ComposerBuiltinAction {
  const ComposerBuiltinAction({required this.action, required this.arg});

  final String action;
  final String arg;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'action': action,
    'draft_arg': arg,
  };
}

/// 提交给上层（SessionCommandPort / 本地 Outbox）的发送请求。
class ComposerSubmitRequest {
  const ComposerSubmitRequest({
    required this.promptId,
    required this.scope,
    required this.wireText,
    required this.displayText,
    required this.content,
    required this.skills,
    this.commandAction,
    required this.delivery,
    required this.clientYjsUpdate,
    required this.attachments,
    required this.commandState,
  });

  /// 用户手势创建时生成一次并持久化的幂等键；重试必须复用同一个值。
  final String promptId;
  final DraftScope scope;
  final String wireText;
  final String displayText;
  final List<Map<String, dynamic>> content;
  final List<Map<String, dynamic>>? skills;
  final ComposerBuiltinAction? commandAction;
  final RunningSendMode delivery;

  /// 本地 Y.Doc 全量 update 字节的 base64 表示。
  final String clientYjsUpdate;
  final List<ComposerSendAttachment> attachments;
  final ComposerCommandState commandState;

  String get clientYjsUpdateBase64 => clientYjsUpdate;
  String? get draftUlid => scope.draftUlid;

  /// 冻结 payload（供本地 Outbox `frozen_payload_json` 与 fixed_payload 重投使用）。
  Map<String, dynamic> toFrozenPayloadJson() {
    return <String, dynamic>{
      'content': content,
      if (skills != null && skills!.isNotEmpty) 'skills': skills,
      'delivery': delivery.wireValue,
      'agent_id': scope.agentId,
      if (commandAction != null) 'builtin_action': commandAction!.toJson(),
      'wire_text': wireText,
      'prompt_id': promptId,
      'scope_key': scope.scopeKey,
      'draft_ulid': scope.draftUlid,
      'attachments': <Map<String, dynamic>>[
        for (final attachment in attachments)
          <String, dynamic>{
            'attId': attachment.attId,
            'kind': attachment.kind,
            'name': attachment.name,
            'upstream_file_id': attachment.upstreamFileId,
            'source_path_on_host': attachment.sourcePathOnHost,
          },
      ],
    };
  }
}

/// 上层发送结果。
class ComposerSubmitResult {
  const ComposerSubmitResult({
    this.accepted = true,
    this.submitted = true,
    this.updatedDocStateBase64,
    this.errorMessage,
    this.jobId,
  });

  final bool accepted;
  final bool submitted;

  /// Gateway `consume_room` 成功后返回的消费后全量 Yjs state（base64）。
  final String? updatedDocStateBase64;
  final String? errorMessage;
  final String? jobId;

  bool get isSuccess => accepted && errorMessage == null;

  factory ComposerSubmitResult.success({
    String? updatedDocStateBase64,
    String? jobId,
  }) {
    return ComposerSubmitResult(
      accepted: true,
      submitted: true,
      updatedDocStateBase64: updatedDocStateBase64,
      jobId: jobId,
    );
  }

  factory ComposerSubmitResult.failure(String message) {
    return ComposerSubmitResult(
      accepted: false,
      submitted: false,
      errorMessage: message,
    );
  }
}

typedef PromptSubmitHandler = Future<ComposerSubmitResult> Function(
  ComposerSubmitRequest request,
);

/// 内置命令专用回调（`/compact` 等不得走普通 `onSubmit`）。
typedef BuiltinActionSubmitHandler = Future<ComposerSubmitResult> Function(
  String action,
  String arg,
  ComposerSubmitRequest request,
);

/// 草稿模式切换/绑定通知（供云端 transport 切换订阅房间）。
typedef RoomChangeCallback = void Function(
  String roomKey,
  String mode,
  DraftScope scope,
);

/// 图片编辑器调起抽象：传入源文件绝对路径，返回编辑后新文件绝对路径
///（`null` 表示取消）。测试注入 fake 即可避免平台插件。
typedef ImageEditorLauncher = Future<String?> Function(String sourceFilePath);

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
