import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/update/application/app_update_controller.dart';
import 'package:kimi_client/features/update/data/app_update_service.dart';
import 'package:kimi_client/features/update/domain/app_update_models.dart';

class _FakeService extends AppUpdateService {
  _FakeService() : super(dio: Dio(), platform: AppUpdatePlatform());

  String current = '0.3.9';
  AppUpdateRelease? latest;
  Object? checkError;
  int checkCalls = 0;
  Completer<void>? checkGate;
  int installCalls = 0;
  bool returnNeedsPermission = false;
  bool installNowAllowed = false;
  Completer<File>? downloadCompleter;

  @override
  bool get isSupported => true;

  @override
  Future<String> currentVersion() async => current;

  @override
  Future<AppUpdateRelease?> checkLatest() async {
    checkCalls++;
    await checkGate?.future;
    final err = checkError;
    if (err != null) throw err;
    return latest;
  }

  @override
  Future<File> downloadApk({
    required AppUpdateRelease release,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
    String? directoryOverride,
  }) {
    onProgress?.call(0.25);
    final completer = Completer<File>();
    downloadCompleter = completer;
    cancelToken?.whenCancel.then((_) {
      if (!completer.isCompleted) {
        completer.completeError(
          DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.cancel,
          ),
        );
      }
    });
    return completer.future;
  }

  @override
  Future<AppInstallOutcome> installApk(File apk) async {
    installCalls++;
    if (returnNeedsPermission) {
      return const AppInstallOutcome.needsPermission();
    }
    return const AppInstallOutcome.opened();
  }

  @override
  Future<bool> canInstallPackagesNow() async => installNowAllowed;

  @override
  Future<bool> openReleasePage(String url) async => true;
}

AppUpdateRelease _release([String tag = 'v0.3.10']) {
  return AppUpdateRelease(
    version: tag.replaceFirst('v', ''),
    tagName: tag,
    releaseUrl: 'https://example.test/release/$tag',
    notes: '## 修复\n- 优化',
    assets: const <AppUpdateAsset>[
      AppUpdateAsset(
        name: 'kimimi-client_0.3.10_android-arm64-v8a.apk',
        downloadUrl: 'https://example.test/a.apk',
        sizeBytes: 100,
      ),
    ],
  );
}

void main() {
  test('手动检查与静默检查：有新版、已最新、并发单飞与失败分支', () async {
    final service = _FakeService()..latest = _release();
    final controller = AppUpdateController(service: service);
    addTearDown(controller.dispose);

    final gate = Completer<void>();
    service.checkGate = gate;
    final f1 = controller.check(manual: true);
    final f2 = controller.check(manual: true);
    await pumpEventQueue(times: 10);
    expect(service.checkCalls, 1);
    gate.complete();
    await Future.wait(<Future<void>>[f1, f2]);
    expect(controller.status, AppUpdateStatus.available);
    expect(controller.release?.version, '0.3.10');
    expect(controller.currentVersion, '0.3.9');

    service.checkGate = null;
    service.latest = null;
    await controller.check(manual: true);
    expect(controller.status, AppUpdateStatus.upToDate);

    // 另一实例测静默失败不打扰用户。
    final service2 = _FakeService()..checkError = Exception('offline');
    final controller2 = AppUpdateController(service: service2);
    addTearDown(controller2.dispose);
    await controller2.check(manual: false);
    expect(controller2.status, AppUpdateStatus.idle);
    expect(controller2.errorKind, isNull);

    await controller2.check(manual: true);
    expect(controller2.status, AppUpdateStatus.error);
    expect(controller2.errorKind, AppUpdateFailureKind.network);
  });

  test('下载进度、取消恢复与完成后立即安装', () async {
    final service = _FakeService()..latest = _release();
    final controller = AppUpdateController(service: service);
    addTearDown(controller.dispose);
    await controller.check(manual: true);

    final d1 = controller.download();
    expect(controller.status, AppUpdateStatus.downloading);
    expect(controller.progress, 0.25);

    controller.cancelDownload();
    await d1;
    expect(controller.status, AppUpdateStatus.available);
    expect(controller.errorKind, isNull);

    final d2 = controller.download();
    service.downloadCompleter!.complete(File('/tmp/fake-verified.apk'));
    await d2;
    expect(controller.status, AppUpdateStatus.readyToInstall);
    expect(controller.progress, 1.0);

    await controller.install();
    expect(service.installCalls, 1);
    expect(controller.needsInstallPermission, isFalse);
  });

  test('安装权限未授予时提示授权，回到前台检测到权限后自动续装一次', () async {
    final service = _FakeService()
      ..latest = _release()
      ..returnNeedsPermission = true;
    final controller = AppUpdateController(service: service);
    addTearDown(controller.dispose);
    await controller.check(manual: true);
    final downloadFuture = controller.download();
    service.downloadCompleter!.complete(File('/tmp/fake-verified.apk'));
    await downloadFuture;

    await controller.install();
    expect(controller.needsInstallPermission, isTrue);
    expect(service.installCalls, 1);

    await controller.resumePendingInstallIfAllowed();
    expect(service.installCalls, 1);

    service.returnNeedsPermission = false;
    service.installNowAllowed = true;
    await controller.resumePendingInstallIfAllowed();
    expect(service.installCalls, 2);
    expect(controller.needsInstallPermission, isFalse);
  });
}
