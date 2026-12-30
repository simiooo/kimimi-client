import 'package:file_picker/file_picker.dart' as fp;
import 'package:image_picker/image_picker.dart' as ip;

import '../domain/composer_models.dart';

/// 选入附件前的临时结果（尚未复制到私有目录）。
class PickedAttachment {
  const PickedAttachment({
    required this.path,
    this.name,
    this.mimeType,
    this.compressed = false,
  });

  final String path;
  final String? name;
  final String? mimeType;

  /// 是否已经过上传前压缩（来自 [ComposerImageCompressor]）。
  final bool compressed;
}

/// 相册/拍照选择器抽象（测试注入 fake，避免触发平台插件）。
abstract class ImageSourcePicker {
  Future<List<PickedAttachment>> pickImages({bool fromCamera = false});
}

/// 文件选择器抽象。
abstract class FilePickerAdapter {
  Future<List<PickedAttachment>> pickFiles();
}

/// 生产默认实现：包装 `image_picker`。
class DefaultImageSourcePicker implements ImageSourcePicker {
  DefaultImageSourcePicker({ip.ImagePicker? picker})
    : _picker = picker ?? ip.ImagePicker();

  final ip.ImagePicker _picker;

  @override
  Future<List<PickedAttachment>> pickImages({bool fromCamera = false}) async {
    if (fromCamera) {
      final file = await _picker.pickImage(source: ip.ImageSource.camera);
      if (file == null) return const <PickedAttachment>[];
      return <PickedAttachment>[
        PickedAttachment(path: file.path, name: file.name),
      ];
    }
    final files = await _picker.pickMultiImage();
    return <PickedAttachment>[
      for (final file in files)
        PickedAttachment(path: file.path, name: file.name),
    ];
  }
}

/// 生产默认实现：包装 `file_picker`。
class DefaultFilePickerAdapter implements FilePickerAdapter {
  @override
  Future<List<PickedAttachment>> pickFiles() async {
    final files = await fp.FilePicker.pickFiles();
    final result = <PickedAttachment>[];
    for (final file in files) {
      final path = file.path;
      if (path == null || path.isEmpty) continue;
      result.add(PickedAttachment(path: path, name: file.name));
    }
    return result;
  }
}

/// 推断附件 kind（image / video / file）。
String inferAttachmentKind({String? mimeType, String? fileName}) {
  final mime = (mimeType ?? '').toLowerCase();
  if (mime.startsWith('image/')) return ComposerAttachmentKinds.image;
  if (mime.startsWith('video/')) return ComposerAttachmentKinds.video;
  final ext = _extension(fileName ?? '');
  switch (ext) {
    case 'png':
    case 'jpg':
    case 'jpeg':
    case 'gif':
    case 'webp':
    case 'bmp':
    case 'heic':
    case 'heif':
      return ComposerAttachmentKinds.image;
    case 'mp4':
    case 'mov':
    case 'm4v':
    case 'webm':
    case 'avi':
    case 'mkv':
      return ComposerAttachmentKinds.video;
    default:
      return ComposerAttachmentKinds.file;
  }
}

String inferMimeType(String fileName) {
  final ext = _extension(fileName);
  switch (ext) {
    case 'png':
      return 'image/png';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'gif':
      return 'image/gif';
    case 'webp':
      return 'image/webp';
    case 'heic':
    case 'heif':
      return 'image/heic';
    case 'mp4':
      return 'video/mp4';
    case 'mov':
      return 'video/quicktime';
    case 'webm':
      return 'video/webm';
    case 'pdf':
      return 'application/pdf';
    case 'txt':
    case 'md':
    case 'dart':
    case 'go':
    case 'json':
    case 'yaml':
    case 'yml':
      return 'text/plain';
    default:
      return 'application/octet-stream';
  }
}

String _extension(String fileName) {
  final slash = fileName.lastIndexOf('/');
  final base = slash >= 0 ? fileName.substring(slash + 1) : fileName;
  final dot = base.lastIndexOf('.');
  if (dot < 0 || dot == base.length - 1) return '';
  return base.substring(dot + 1).toLowerCase();
}
