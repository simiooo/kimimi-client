import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

import '../domain/composer_models.dart';
import 'attachment_pickers.dart';

/// 一次图片压缩的产物（已写入系统临时目录的新文件，不覆盖原图）。
class CompressedImageResult {
  const CompressedImageResult({
    required this.path,
    required this.extension,
    required this.mimeType,
    required this.compressed,
  });

  /// 压缩后的临时文件绝对路径。
  final String path;

  /// 输出文件扩展名（不含点，如 `jpg` / `png`）。
  final String extension;

  /// 输出文件 MIME 类型。
  final String mimeType;

  /// 是否确实经过压缩重编码。
  final bool compressed;
}

/// 图片上传前压缩器抽象（测试注入 fake，避免触发平台插件）。
abstract interface class ComposerImageCompressor {
  /// 返回压缩结果；返回 `null` 表示跳过压缩或失败，调用方应回退使用原图路径。
  Future<CompressedImageResult?> compressForUpload(
    String sourcePath, {
    required String fileName,
    String? mimeType,
  });
}

/// 调用 `flutter_image_compress` 压缩图片并将其写入系统临时目录。
///
/// - 跳过 gif / svg 等非静态或矢量格式；
/// - 小于 500 KB 且非 HEIC/HEIF 的图片直接跳过（避免有损重编码浪费时间）；
/// - 长边约束约 2048px（插件语义：只缩小不放大）；
/// - PNG 保留 PNG（quality 90），其余（jpg/webp/heic/heif 等）转 JPEG（quality 85）；
/// - 插件返回空、结果比原图更大、或抛出任何异常（含测试环境缺失平台实现）时
///   静默返回 `null`，由调用方回退原图。
class FlutterImageCompressor implements ComposerImageCompressor {
  FlutterImageCompressor({
    CompressFileInvoker? compressFile,
    this.tempDirectory,
  }) : _compressFile = compressFile ?? _defaultCompressFile;

  final CompressFileInvoker _compressFile;
  final Directory? tempDirectory;

  static const int maxDimension = 2048;
  static const int jpegQuality = 85;
  static const int pngQuality = 90;
  static const int skipSmallBytes = 500 * 1024;

  static int _sequence = 0;

  static Future<Uint8List?> _defaultCompressFile(
    String path, {
    required int minWidth,
    required int minHeight,
    required int quality,
    required CompressFormat format,
  }) {
    return FlutterImageCompress.compressWithFile(
      path,
      minWidth: minWidth,
      minHeight: minHeight,
      quality: quality,
      format: format,
    );
  }

  @override
  Future<CompressedImageResult?> compressForUpload(
    String sourcePath, {
    required String fileName,
    String? mimeType,
  }) async {
    try {
      final ext = _extensionOf(fileName).isNotEmpty
          ? _extensionOf(fileName)
          : _extensionOf(sourcePath);
      if (ext == 'gif' || ext == 'svg') return null;
      final sourceFile = File(sourcePath);
      if (!sourceFile.existsSync()) return null;
      final originalSize = sourceFile.lengthSync();
      if (originalSize <= 0) return null;
      final isHeic = ext == 'heic' || ext == 'heif';
      if (!isHeic && originalSize < skipSmallBytes) return null;

      final normalizedMime = (mimeType ?? '').trim().toLowerCase();
      final keepPng = normalizedMime == 'image/png' || ext == 'png';
      final format = keepPng ? CompressFormat.png : CompressFormat.jpeg;
      final quality = keepPng ? pngQuality : jpegQuality;
      final outExt = keepPng ? 'png' : 'jpg';
      final outMime = keepPng ? 'image/png' : 'image/jpeg';

      final bytes = await _compressFile(
        sourcePath,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality,
        format: format,
      );
      if (bytes == null || bytes.isEmpty) return null;
      if (bytes.length >= originalSize) return null;

      final dir = tempDirectory ?? Directory.systemTemp;
      _sequence++;
      final target = File(
        '${dir.path}${Platform.pathSeparator}'
        'composer_cmp_${DateTime.now().microsecondsSinceEpoch}_$_sequence.$outExt',
      );
      await target.writeAsBytes(bytes, flush: true);
      return CompressedImageResult(
        path: target.path,
        extension: outExt,
        mimeType: outMime,
        compressed: true,
      );
    } catch (_) {
      return null;
    }
  }
}

typedef CompressFileInvoker = Future<Uint8List?> Function(
  String path, {
  required int minWidth,
  required int minHeight,
  required int quality,
  required CompressFormat format,
});

String _extensionOf(String pathOrName) {
  final slash = pathOrName.lastIndexOf('/');
  final base = slash >= 0 ? pathOrName.substring(slash + 1) : pathOrName;
  final dot = base.lastIndexOf('.');
  if (dot < 0 || dot == base.length - 1) return '';
  return base.substring(dot + 1).toLowerCase();
}

/// 供 UI 复用：把附件名称的扩展名替换为压缩输出扩展名。
String replaceFileExtension(String fileName, String newExtension) {
  final dot = fileName.lastIndexOf('.');
  final base = dot > 0 ? fileName.substring(0, dot) : fileName;
  return '$base.$newExtension';
}

/// 根据 MIME/扩展名推断图片是否属于可压缩的静态位图（非 gif/svg）。
bool isCompressibleImageMime({String? mimeType, String? fileName}) {
  if (inferAttachmentKind(mimeType: mimeType, fileName: fileName) !=
      ComposerAttachmentKinds.image) {
    return false;
  }
  final ext = _extensionOf(fileName ?? '');
  return ext != 'gif' && ext != 'svg';
}
