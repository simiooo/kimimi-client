import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter/foundation.dart';

import '../data/app_update_service.dart';
import '../domain/app_update_models.dart';

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  error,
}

final ChangeNotifierProvider<AppUpdateController> appUpdateControllerProvider =
    ChangeNotifierProvider<AppUpdateController>((ref) {
      return AppUpdateController();
    });

class AppUpdateController extends ChangeNotifier {
  AppUpdateController({AppUpdateService? service})
    : _service = service ?? AppUpdateService();

  final AppUpdateService _service;

  AppUpdateStatus _status = AppUpdateStatus.idle;
  AppUpdateRelease? _release;
  String _currentVersion = '';
  double _progress = 0;
  File? _apkFile;
  String? _downloadedVersion;
  AppUpdateFailureKind? _errorKind;
  bool _needsInstallPermission = false;
  bool _installing = false;
  CancelToken? _cancelToken;
  Future<void>? _checkFuture;
  bool _disposed = false;

  AppUpdateStatus get status => _status;
  AppUpdateRelease? get release => _release;
  String get currentVersion => _currentVersion;
  double get progress => _progress;
  File? get apkFile => _apkFile;
  AppUpdateFailureKind? get errorKind => _errorKind;
  bool get needsInstallPermission => _needsInstallPermission;
  bool get isChecking => _status == AppUpdateStatus.checking;
  bool get isDownloading => _status == AppUpdateStatus.downloading;
  bool get supportsAutoCheck => _service.isSupported;

  Future<void> check({bool manual = true}) {
    final existing = _checkFuture;
    if (existing != null) return existing;
    final previousStatus = _status;
    final future = _runCheck(manual: manual, previousStatus: previousStatus);
    _checkFuture = future;
    return future;
  }

  Future<void> _runCheck({
    required bool manual,
    required AppUpdateStatus previousStatus,
  }) async {
    try {
      if (!_disposed) {
        _status = AppUpdateStatus.checking;
        if (manual) _errorKind = null;
        _notify();
      }
      final current = await _service.currentVersion();
      final latest = await _service.checkLatest();
      if (_disposed) return;
      _currentVersion = current;
      if (latest != null) {
        _release = latest;
        _needsInstallPermission = false;
        _errorKind = null;
        if (_downloadedVersion == latest.version &&
            _apkFile != null &&
            _apkFile!.existsSync()) {
          _status = AppUpdateStatus.readyToInstall;
        } else {
          _apkFile = null;
          _downloadedVersion = null;
          _status = AppUpdateStatus.available;
        }
      } else {
        if (_status != AppUpdateStatus.readyToInstall) {
          _status = AppUpdateStatus.upToDate;
        }
      }
    } catch (_) {
      if (_disposed) return;
      if (manual) {
        if (_release != null) {
          _status = AppUpdateStatus.available;
        } else {
          _status = AppUpdateStatus.error;
        }
        _errorKind = AppUpdateFailureKind.network;
      } else {
        _status = previousStatus == AppUpdateStatus.checking
            ? AppUpdateStatus.idle
            : previousStatus;
      }
    } finally {
      _checkFuture = null;
      if (!_disposed) _notify();
    }
  }

  Future<void> download() async {
    final release = _release;
    if (release == null || _status == AppUpdateStatus.downloading) return;
    _cancelToken = CancelToken();
    _status = AppUpdateStatus.downloading;
    _progress = 0;
    _errorKind = null;
    _needsInstallPermission = false;
    _notify();
    try {
      final file = await _service.downloadApk(
        release: release,
        cancelToken: _cancelToken,
        onProgress: (value) {
          _progress = value;
          _notify();
        },
      );
      if (_disposed) return;
      _apkFile = file;
      _downloadedVersion = release.version;
      _progress = 1;
      _status = AppUpdateStatus.readyToInstall;
    } on DioException catch (e) {
      if (_disposed) return;
      if (CancelToken.isCancel(e)) {
        _status = AppUpdateStatus.available;
      } else {
        _status = AppUpdateStatus.available;
        _errorKind = AppUpdateFailureKind.download;
      }
    } on AppUpdateException catch (e) {
      if (_disposed) return;
      _status = AppUpdateStatus.available;
      _errorKind = e.kind == AppUpdateFailureKind.network
          ? AppUpdateFailureKind.download
          : e.kind;
    } catch (_) {
      if (_disposed) return;
      _status = AppUpdateStatus.available;
      _errorKind = AppUpdateFailureKind.download;
    } finally {
      _cancelToken = null;
      if (!_disposed) _notify();
    }
  }

  void cancelDownload() {
    _cancelToken?.cancel();
  }

  Future<void> install() async {
    final file = _apkFile;
    if (file == null || _installing) return;
    _installing = true;
    _errorKind = null;
    _needsInstallPermission = false;
    _notify();
    try {
      final outcome = await _service.installApk(file);
      if (_disposed) return;
      if (outcome.needsPermission) {
        _needsInstallPermission = true;
      } else if (!outcome.opened) {
        _errorKind = AppUpdateFailureKind.install;
      }
    } catch (_) {
      if (!_disposed) _errorKind = AppUpdateFailureKind.install;
    } finally {
      _installing = false;
      if (!_disposed) _notify();
    }
  }

  /// 从系统「安装未知应用」授权页返回时，若权限已放开则自动续装一次。
  Future<void> resumePendingInstallIfAllowed() async {
    if (!_needsInstallPermission || _installing || _apkFile == null) return;
    try {
      final allowed = await _service.canInstallPackagesNow();
      if (!allowed || _disposed || !_needsInstallPermission) return;
      await install();
    } catch (_) {}
  }

  Future<void> openReleasePage() async {
    final url =
        _release?.releaseUrl ??
        'https://github.com/$kAppUpdateRepoSlug/releases/latest';
    await _service.openReleasePage(url);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelToken?.cancel();
    super.dispose();
  }
}
