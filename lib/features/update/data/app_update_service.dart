import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/app_update_models.dart';

const String kAppUpdateRepoSlug = 'simiooo/kimimi-client';

enum AppUpdateFailureKind { network, download, checksum, noApk, install }

class AppUpdateException implements Exception {
  const AppUpdateException(this.kind, [this.cause]);

  final AppUpdateFailureKind kind;
  final Object? cause;

  @override
  String toString() => 'AppUpdateException($kind, $cause)';
}

class AppInstallOutcome {
  const AppInstallOutcome._({
    required this.opened,
    required this.needsPermission,
  });

  const AppInstallOutcome.opened()
    : this._(opened: true, needsPermission: false);
  const AppInstallOutcome.needsPermission()
    : this._(opened: false, needsPermission: true);
  const AppInstallOutcome.failed()
    : this._(opened: false, needsPermission: false);

  final bool opened;
  final bool needsPermission;
}

/// 原生与系统能力边界，单测注入假实现，不触真平台通道。
class AppUpdatePlatform {
  const AppUpdatePlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('kimimi/app_update');

  final MethodChannel _channel;

  bool get isAndroid => !kIsWeb && Platform.isAndroid;

  Future<String> currentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version.trim();
  }

  Future<List<String>> supportedAbis() async {
    try {
      final list = await _channel.invokeListMethod<String>('getSupportedAbis');
      if (list != null && list.isNotEmpty) return list;
    } catch (_) {}
    return isAndroid ? const <String>['arm64-v8a'] : const <String>[];
  }

  Future<String> tempDirPath() async {
    final dir = await getTemporaryDirectory();
    return dir.path;
  }

  Future<bool> canRequestInstallPackages() async {
    if (!isAndroid) return true;
    try {
      final value = await _channel.invokeMethod<bool>(
        'canRequestInstallPackages',
      );
      return value ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await _channel.invokeMethod<void>('openInstallPermissionSettings');
  }

  Future<bool> openApk(String path) async {
    final result = await OpenFilex.open(
      path,
      type: 'application/vnd.android.package-archive',
    );
    return result.type == ResultType.done;
  }

  Future<bool> openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

class AppUpdateService {
  AppUpdateService({Dio? dio, AppUpdatePlatform? platform})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              headers: const <String, dynamic>{
                'Accept': 'application/vnd.github+json',
                'X-GitHub-Api-Version': '2022-11-28',
              },
            ),
          ),
      _platform = platform ?? const AppUpdatePlatform();

  final Dio _dio;
  final AppUpdatePlatform _platform;

  bool get isSupported => _platform.isAndroid;

  Future<String> currentVersion() => _platform.currentVersion();

  Future<List<String>> supportedAbis() => _platform.supportedAbis();

  Future<AppUpdateRelease?> fetchLatestRelease() async {
    try {
      final response = await _dio.get<dynamic>(
        'https://api.github.com/repos/$kAppUpdateRepoSlug/releases/latest',
        options: Options(
          receiveTimeout: const Duration(seconds: 15),
          headers: const <String, dynamic>{
            'Accept': 'application/vnd.github+json',
          },
        ),
      );
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data is! Map) {
        throw const AppUpdateException(AppUpdateFailureKind.network);
      }
      final map = Map<String, dynamic>.from(data);
      if (map['draft'] == true || map['prerelease'] == true) return null;
      final tag = (map['tag_name'] as String?)?.trim() ?? '';
      if (tag.isEmpty) return null;
      return AppUpdateRelease.fromJson(map);
    } on AppUpdateException {
      rethrow;
    } catch (e) {
      throw AppUpdateException(AppUpdateFailureKind.network, e);
    }
  }

  Future<AppUpdateRelease?> checkLatest() async {
    final current = await _platform.currentVersion();
    final latest = await fetchLatestRelease();
    if (latest == null) return null;
    if (compareAppVersions(latest.version, current) <= 0) return null;
    return latest;
  }

  /// 下载到 `.part` 临时文件，完成并校验 SHA-256 后再原子改名为 `.apk`。
  Future<File> downloadApk({
    required AppUpdateRelease release,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
    String? directoryOverride,
  }) async {
    final abis = await _platform.supportedAbis();
    final asset = release.apkAssetForAbis(abis);
    if (asset == null) {
      throw const AppUpdateException(AppUpdateFailureKind.noApk);
    }
    final baseDir =
        directoryOverride ?? '${await _platform.tempDirPath()}/app_updates';
    final dir = Directory(baseDir);
    await dir.create(recursive: true);
    final partPath = '$baseDir/${asset.name}.part';
    final finalPath = '$baseDir/${asset.name}';
    final partFile = File(partPath);
    final finalFile = File(finalPath);
    if (partFile.existsSync()) partFile.deleteSync();

    try {
      await _dio.download(
        asset.downloadUrl,
        partPath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          final expected = total > 0 ? total : asset.sizeBytes;
          if (expected <= 0 || onProgress == null) return;
          final ratio = (received / expected).clamp(0.0, 1.0);
          onProgress(ratio);
        },
        options: Options(
          receiveTimeout: const Duration(seconds: 90),
          sendTimeout: const Duration(seconds: 20),
        ),
      );
      if (!partFile.existsSync()) {
        throw const AppUpdateException(AppUpdateFailureKind.download);
      }
      final actualBytes = partFile.lengthSync();
      if (actualBytes <= 0 ||
          (asset.sizeBytes > 0 && actualBytes != asset.sizeBytes)) {
        throw const AppUpdateException(AppUpdateFailureKind.download);
      }

      final checksumAsset = release.checksumAsset;
      if (checksumAsset != null) {
        try {
          final sumResp = await _dio.get<dynamic>(
            checksumAsset.downloadUrl,
            cancelToken: cancelToken,
            options: Options(
              responseType: ResponseType.plain,
              receiveTimeout: const Duration(seconds: 15),
            ),
          );
          final body = sumResp.data?.toString() ?? '';
          final expectedHash = findChecksumForFile(body, asset.name);
          if (expectedHash != null) {
            final digest = await sha256.bind(partFile.openRead()).first;
            if (digest.toString().toLowerCase() != expectedHash) {
              throw const AppUpdateException(AppUpdateFailureKind.checksum);
            }
          }
        } on DioException catch (e) {
          if (CancelToken.isCancel(e)) rethrow;
          throw AppUpdateException(AppUpdateFailureKind.download, e);
        }
      }

      if (finalFile.existsSync()) finalFile.deleteSync();
      return await partFile.rename(finalPath);
    } on AppUpdateException {
      if (partFile.existsSync()) {
        try {
          partFile.deleteSync();
        } catch (_) {}
      }
      rethrow;
    } on DioException catch (e) {
      if (!CancelToken.isCancel(e) && partFile.existsSync()) {
        try {
          partFile.deleteSync();
        } catch (_) {}
      }
      if (CancelToken.isCancel(e)) rethrow;
      throw AppUpdateException(AppUpdateFailureKind.download, e);
    } catch (e) {
      if (partFile.existsSync()) {
        try {
          partFile.deleteSync();
        } catch (_) {}
      }
      throw AppUpdateException(AppUpdateFailureKind.download, e);
    }
  }

  Future<AppInstallOutcome> installApk(File apk) async {
    if (!apk.existsSync()) {
      return const AppInstallOutcome.failed();
    }
    try {
      final allowed = await _platform.canRequestInstallPackages();
      if (!allowed) {
        await _platform.openInstallPermissionSettings();
        return const AppInstallOutcome.needsPermission();
      }
      final opened = await _platform.openApk(apk.path);
      return opened
          ? const AppInstallOutcome.opened()
          : const AppInstallOutcome.failed();
    } catch (e) {
      return const AppInstallOutcome.failed();
    }
  }

  Future<bool> openReleasePage(String url) => _platform.openExternalUrl(url);

  Future<bool> canInstallPackagesNow() => _platform.canRequestInstallPackages();
}
