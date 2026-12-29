import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 草稿附件的本机私有文件存储（相对 ApplicationSupportDirectory 相对路径）。
///
/// 所有落库路径均存相对路径，防止 iOS 沙盒 UUID 变化导致绝对路径失效。
/// 测试注入 [rootDirectoryProvider] 返回临时目录。
class DraftFileStore {
  DraftFileStore({Future<Directory> Function()? rootDirectoryProvider})
    : _rootDirectoryProvider =
          rootDirectoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _rootDirectoryProvider;

  Future<Directory> rootDirectory() => _rootDirectoryProvider();

  /// 作用域目录哈希（前 16 位十六进制）。
  String scopeHash({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
  }) {
    final digest = sha256.convert(
      utf8.encode('$hostId\u0000$ownerUserKey\u0000$scopeKey'),
    );
    return digest.toString().substring(0, 16);
  }

  Future<File> resolveFile(String relativePath) async {
    final root = await rootDirectory();
    return File(p.join(root.path, relativePath));
  }

  Future<bool> exists(String relativePath) async {
    if (relativePath.isEmpty) return false;
    try {
      final file = await resolveFile(relativePath);
      return await file.exists();
    } catch (_) {
      return false;
    }
  }

  /// 把选中的文件立即复制到应用私有持久目录，返回相对路径。
  Future<String> importFile({
    required File source,
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String originalName,
    String? suffix,
  }) async {
    final hash = scopeHash(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
    );
    final ext = _safeExtension(originalName);
    final tail = suffix == null || suffix.isEmpty ? '' : '_$suffix';
    final fileName = '$attId$tail$ext';
    final relPath = p.join('draft_attachments', hash, fileName);
    final root = await rootDirectory();
    final dest = File(p.join(root.path, relPath));
    await dest.parent.create(recursive: true);
    await source.copy(dest.path);
    return relPath;
  }

  /// 保存编辑后的 PNG 字节为新文件（不覆盖母本），返回相对路径。
  Future<String> saveEditedBytes({
    required Uint8List bytes,
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String editId,
  }) async {
    final hash = scopeHash(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
    );
    final relPath = p.join(
      'draft_attachments',
      hash,
      '${attId}_edited_$editId.png',
    );
    final root = await rootDirectory();
    final dest = File(p.join(root.path, relPath));
    await dest.parent.create(recursive: true);
    await dest.writeAsBytes(bytes, flush: true);
    return relPath;
  }

  /// 复制外部绝对路径（例如编辑器导出的新文件）到私有目录新文件。
  Future<String> importEditedFile({
    required File source,
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String editId,
  }) async {
    final hash = scopeHash(
      hostId: hostId,
      ownerUserKey: ownerUserKey,
      scopeKey: scopeKey,
    );
    final ext = _safeExtension(source.path);
    final relPath = p.join(
      'draft_attachments',
      hash,
      '${attId}_edited_$editId$ext',
    );
    final root = await rootDirectory();
    final dest = File(p.join(root.path, relPath));
    await dest.parent.create(recursive: true);
    await source.copy(dest.path);
    return relPath;
  }

  Future<void> deleteRelative(String relativePath) async {
    if (relativePath.isEmpty) return;
    try {
      final file = await resolveFile(relativePath);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清理失败不影响草稿主流程。
    }
  }

  String _safeExtension(String fileName) {
    final ext = p.extension(fileName).toLowerCase();
    if (ext.isEmpty || ext == '.') return '.bin';
    final cleaned = ext.replaceAll(RegExp(r'[^a-z0-9.]'), '');
    return cleaned.length > 1 ? cleaned : '.bin';
  }
}
