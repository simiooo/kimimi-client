import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/settings/presentation/settings_page.dart';
import 'package:kimi_client/features/update/application/app_update_controller.dart';
import 'package:kimi_client/features/update/data/app_update_service.dart';
import 'package:kimi_client/features/update/domain/app_update_models.dart';
import 'package:material_ui/material_ui.dart';

class _FakeService extends AppUpdateService {
  _FakeService() : super(dio: Dio(), platform: AppUpdatePlatform());

  AppUpdateRelease? latest;
  Completer<File>? downloadCompleter;
  int installCalls = 0;

  @override
  bool get isSupported => true;

  @override
  Future<String> currentVersion() async => '0.3.9';

  @override
  Future<AppUpdateRelease?> checkLatest() async => latest;

  @override
  Future<File> downloadApk({
    required AppUpdateRelease release,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
    String? directoryOverride,
  }) {
    onProgress?.call(0.4);
    final c = Completer<File>();
    downloadCompleter = c;
    return c.future;
  }

  @override
  Future<AppInstallOutcome> installApk(File apk) async {
    installCalls++;
    return const AppInstallOutcome.opened();
  }

  @override
  Future<bool> openReleasePage(String url) async => true;
}

Future<void> _pumpSheet(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('设置页版本入口显示新版本提示并打开更新弹窗完成下载安装', (tester) async {
    final service = _FakeService()
      ..latest = AppUpdateRelease(
        version: '0.3.10',
        tagName: 'v0.3.10',
        releaseUrl: 'https://example.test/r',
        notes: '## 优化\n- 修复问题',
        assets: const <AppUpdateAsset>[
          AppUpdateAsset(
            name: 'kimimi-client_0.3.10_android-arm64-v8a.apk',
            downloadUrl: 'https://example.test/a.apk',
            sizeBytes: 20 * 1024 * 1024,
          ),
        ],
      );
    final controller = AppUpdateController(service: service);
    await controller.check(manual: true);
    expect(controller.status, AppUpdateStatus.available);

    await tester.pumpWidget(
      MaterialApp(
        theme: KimiTheme.light(),
        home: SettingsPage(
          appVersion: '0.3.9',
          appUpdateController: controller,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const ValueKey('settings-version-label')),
      findsOneWidget,
    );
    expect(find.textContaining('新版本 v0.3.10'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('app-update-entry-tap')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('app-update-entry-tap')));
    await _pumpSheet(tester);

    expect(find.text('应用更新'), findsOneWidget);
    expect(
      find.byKey(const Key('app-update-new-version-title')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('app-update-download-button')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('app-update-progress-bar')), findsOneWidget);
    expect(find.textContaining('正在下载'), findsWidgets);

    service.downloadCompleter!.complete(File('/tmp/fake-update.apk'));
    await tester.pump(const Duration(milliseconds: 100));
    await _pumpSheet(tester);
    expect(find.byKey(const Key('app-update-install-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-update-install-button')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.installCalls, 1);

    // 底部弹窗走根导航器：关闭弹窗后设置页仍在。
    await tester.tap(find.byKey(const Key('gentle_sheet_close')));
    await _pumpSheet(tester);
    expect(find.byKey(const Key('app-update-install-button')), findsNothing);
    expect(find.byKey(const Key('settings-list')), findsOneWidget);

    controller.dispose();
  });
}
