import '../domain/composer_models.dart';
import 'attachment_pickers.dart';

/// 单个草稿同时持有的附件总数上限。
const int kMaxDraftAttachments = 20;

/// 单次批量选择图片的数量上限（超出的图片不加入草稿）。
const int kMaxImageBatchCount = 9;

/// 非图片附件单文件上限：50 MB（低于 Gateway 200 MiB 硬上限，避免手机上传卡死）。
const int kMaxAttachmentFileBytes = 50 * 1024 * 1024;

/// 图片原始文件硬上限：40 MB（压缩后通常 <1–2 MB，先拦下极端损坏/超大文件）。
const int kMaxRawImageBytes = 40 * 1024 * 1024;

/// 待校验的附件候选（只携带元信息，方便纯函数单测不碰文件系统）。
class AttachmentCandidate {
  const AttachmentCandidate({
    required this.path,
    this.name,
    this.mimeType,
    required this.sizeBytes,
    this.exists = true,
    this.isImageOverride,
  }) : assert(sizeBytes >= 0, 'sizeBytes must not be negative');

  final String path;
  final String? name;
  final String? mimeType;
  final int sizeBytes;
  final bool exists;
  final bool? isImageOverride;

  String get displayName {
    final explicit = name?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final slash = path.lastIndexOf('/');
    return slash >= 0 && slash < path.length - 1
        ? path.substring(slash + 1)
        : path;
  }

  bool get isImage {
    final override = isImageOverride;
    if (override != null) return override;
    return inferAttachmentKind(mimeType: mimeType, fileName: displayName) ==
        ComposerAttachmentKinds.image;
  }
}

/// 批量校验结果：合法项保留，非法项按原因归类，供 UI 汇总提示。
class AttachmentBatchResult {
  const AttachmentBatchResult({
    required this.accepted,
    required this.droppedForDraftLimit,
    required this.droppedForImageBatchLimit,
    required this.emptyNames,
    required this.missingNames,
    required this.tooLargeImageNames,
    required this.tooLargeFileNames,
  });

  final List<AttachmentCandidate> accepted;

  /// 因 20 个总数上限被拦下的数量。
  final int droppedForDraftLimit;

  /// 因单次最多 9 张图片被拦下的数量。
  final int droppedForImageBatchLimit;

  /// 文件大小为 0 的名称。
  final List<String> emptyNames;

  /// 文件不存在/无法读取的名称。
  final List<String> missingNames;

  /// 超过原始图片硬上限（40 MB）的名称。
  final List<String> tooLargeImageNames;

  /// 超过附件大小上限（50 MB）的名称。
  final List<String> tooLargeFileNames;

  bool get hasRejections =>
      droppedForDraftLimit > 0 ||
      droppedForImageBatchLimit > 0 ||
      emptyNames.isNotEmpty ||
      missingNames.isNotEmpty ||
      tooLargeImageNames.isNotEmpty ||
      tooLargeFileNames.isNotEmpty;
}

/// 纯函数边界校验：逐项检查存在性、空文件、大小与数量上限。
///
/// 合法项按输入顺序保留（部分成功不整批丢弃）；非法项只记录原因。
AttachmentBatchResult evaluateAttachmentBatch(
  List<AttachmentCandidate> candidates, {
  required int existingAttachmentCount,
  int maxDraftAttachments = kMaxDraftAttachments,
  int maxBatchImages = kMaxImageBatchCount,
  int maxRawImageBytes = kMaxRawImageBytes,
  int maxFileBytes = kMaxAttachmentFileBytes,
}) {
  final accepted = <AttachmentCandidate>[];
  final emptyNames = <String>[];
  final missingNames = <String>[];
  final tooLargeImageNames = <String>[];
  final tooLargeFileNames = <String>[];
  var droppedForDraftLimit = 0;
  var droppedForImageBatchLimit = 0;
  var acceptedImages = 0;
  final startingCount = existingAttachmentCount < 0
      ? 0
      : existingAttachmentCount;
  final totalCap = maxDraftAttachments < 0 ? 0 : maxDraftAttachments;
  final imageCap = maxBatchImages < 0 ? 0 : maxBatchImages;

  for (final candidate in candidates) {
    final name = candidate.displayName;
    if (!candidate.exists) {
      missingNames.add(name);
      continue;
    }
    if (candidate.sizeBytes <= 0) {
      emptyNames.add(name);
      continue;
    }
    final isImage = candidate.isImage;
    if (isImage) {
      if (candidate.sizeBytes > maxRawImageBytes) {
        tooLargeImageNames.add(name);
        continue;
      }
      if (acceptedImages >= imageCap) {
        droppedForImageBatchLimit++;
        continue;
      }
    } else if (candidate.sizeBytes > maxFileBytes) {
      tooLargeFileNames.add(name);
      continue;
    }
    if (startingCount + accepted.length >= totalCap) {
      droppedForDraftLimit++;
      continue;
    }
    accepted.add(candidate);
    if (isImage) acceptedImages++;
  }

  return AttachmentBatchResult(
    accepted: accepted,
    droppedForDraftLimit: droppedForDraftLimit,
    droppedForImageBatchLimit: droppedForImageBatchLimit,
    emptyNames: emptyNames,
    missingNames: missingNames,
    tooLargeImageNames: tooLargeImageNames,
    tooLargeFileNames: tooLargeFileNames,
  );
}
