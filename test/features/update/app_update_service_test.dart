import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/update/data/app_update_service.dart';
import 'package:kimi_client/features/update/domain/app_update_models.dart';

import '../../core/api/fake_http_client_adapter.dart';

class _FakePlatform extends AppUpdatePlatform {
  _FakePlatform({this.version = '0.3.9'});

  String version;
  List<String> abis = const <String>['arm64-v8a'];
  bool installAllowed = true;
  bool openResult = true;
  int openSettingsCalls = 0;
  int openApkCalls = 0;

  @override
  bool get isAndroid => true;

  @override
  Future<String> currentVersion() async => version;

  @override
  Future<List<String>> supportedAbis() async => abis;

  @override
  Future<bool> canRequestInstallPackages() async => installAllowed;

  @override
  Future<void> openInstallPermissionSettings() async {
    openSettingsCalls++;
  }

  @override
  Future<bool> openApk(String path) async {
    openApkCalls++;
    return openResult;
  }
}

Map<String, dynamic> _releaseJson({String tag = 'v0.3.10', int arm64Size = 0}) {
  return <String, dynamic>{
    'tag_name': tag,
    'html_url': 'https://github.com/simiooo/kimimi-client/releases/tag/$tag',
    'body': '## 更新\n- 修复若干问题',
    'draft': false,
    'prerelease': false,
    'assets': <Map<String, dynamic>>[
      <String, dynamic>{
        'name': 'kimimi-client_0.3.10_android-x86_64.apk',
        'browser_download_url':
            'https://example.test/dl/kimimi-client_0.3.10_android-x86_64.apk',
        'size': 5,
      },
      <String, dynamic>{
        'name': 'kimimi-client_0.3.10_android-arm64-v8a.apk',
        'browser_download_url': 'https://example.test/dl/kimimi-client_0.3.10_android-arm64-v8a.apk',
        'size': arm64Size,
      },
      <String, dynamic>{
        'name': 'SHA256SUMS.txt',
        'browser_download_url': 'https://example.test/dl/SHA256SUMS.txt',
        'size': 120,
      },
    ],
  };
}

void main() {
  group('版本比较与 ABI 选包纯函数', () {
    test('语义化版本比较覆盖前导 v、build 后缀、预发布与多段数字', () {
      expect(compareAppVersions('v0.3.10', '0.3.9'), greaterThan(0));
      expect(compareAppVersions('0.10.0', '0.9.9'), greaterThan(0));
      expect(compareAppVersions('0.3.9+43', 'v0.3.9'), 0);
      expect(
        compareAppVersions('0.2.0-alpha.10', '0.2.0-alpha.2'),
        greaterThan(0),
      );
      expect(compareAppVersions('0.4.0-alpha.1', '0.4.0'), lessThan(0));
      expect(compareAppVersions('0.4.0', '0.4.0-alpha.2'), greaterThan(0));
    });

    test('按设备 ABI 优先选对应 APK，排除非 kimimi 包并给出兜底', () {
      final release = AppUpdateRelease.fromJson(_releaseJson());
      final arm64 = release.apkAssetForAbis(const <String>['arm64-v8a']);
      expect(arm64?.name, 'kimimi-client_0.3.10_android-arm64-v8a.apk');

      final x86 = release.apkAssetForAbis(const <String>['x86_64']);
      expect(x86?.name, 'kimimi-client_0.3.10_android-x86_64.apk');

      final fallback = release.apkAssetForAbis(const <String>['riscv64']);
      expect(fallback?.name, 'kimimi-client_0.3.10_android-arm64-v8a.apk');

      final onlyOther = pickAndroidApkAsset(
        const <AppUpdateAsset>[
          AppUpdateAsset(
            name: 'other_android-arm64-v8a.apk',
            downloadUrl: 'u',
            sizeBytes: 1,
          ),
        ],
        const <String>['arm64-v8a'],
      );
      expect(onlyOther, isNull);
    });

    test('SHA256SUMS 解析兼容路径、星号与 CRLF', () {
      const body =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa  ./foo.apk\r\n'
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb *dir/bar.apk\n';
      expect(
        findChecksumForFile(body, 'bar.apk'),
        'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      );
      expect(findChecksumForFile(body, 'missing.apk'), isNull);
    });
  });

  group('AppUpdateService 网络与下载校验', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('kimimi-update-test-');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('检查更新：远端版本更新时返回 release，同版本返回 null', () async {
      final adapter = FakeHttpClientAdapter()
        ..fallback = (_) =>
            FakeHttpClientAdapter.responseJson(_releaseJson(tag: 'v0.3.10'));
      final service = AppUpdateService(
        dio: Dio()..httpClientAdapter = adapter,
        platform: _FakePlatform(version: '0.3.9'),
      );
      final found = await service.checkLatest();
      expect(found, isNotNull);
      expect(found!.version, '0.3.10');
      expect(adapter.lastRequest.uri.host, 'api.github.com');

      final sameAdapter = FakeHttpClientAdapter()
        ..fallback = (_) =>
            FakeHttpClientAdapter.responseJson(_releaseJson(tag: 'v0.3.9'));
      final sameService = AppUpdateService(
        dio: Dio()..httpClientAdapter = sameAdapter,
        platform: _FakePlatform(version: '0.3.9'),
      );
      expect(await sameService.checkLatest(), isNull);
    });

    test('下载写入临时目录、核对 SHA-256 后原子改名为 .apk', () async {
      final apkBytes = utf8.encode('fake-apk-binary-content');
      final hash = sha256.convert(apkBytes).toString();
      final adapter = FakeHttpClientAdapter()
        ..fallback = (req) {
          if (req.uri.path.endsWith('SHA256SUMS.txt')) {
            return FakeHttpClientAdapter.responseText(
              '$hash  kimimi-client_0.3.10_android-arm64-v8a.apk\n',
            );
          }
          return ResponseBody.fromBytes(
            apkBytes,
            200,
            headers: <String, List<String>>{
              'content-type': <String>[
                'application/vnd.android.package-archive',
              ],
              'content-length': <String>['${apkBytes.length}'],
            },
          );
        };
      final platform = _FakePlatform();
      final service = AppUpdateService(
        dio: Dio()..httpClientAdapter = adapter,
        platform: platform,
      );
      final release = AppUpdateRelease.fromJson(
        _releaseJson(arm64Size: apkBytes.length),
      );
      var lastProgress = 0.0;
      final file = await service.downloadApk(
        release: release,
        directoryOverride: tempDir.path,
        onProgress: (p) => lastProgress = p,
      );

      expect(file.existsSync(), isTrue);
      expect(
        file.path.endsWith('kimimi-client_0.3.10_android-arm64-v8a.apk'),
        isTrue,
      );
      expect(file.readAsBytesSync(), apkBytes);
      expect(File('${file.path}.part').existsSync(), isFalse);
      expect(lastProgress, 1.0);

      final installOutcome = await service.installApk(file);
      expect(installOutcome.opened, isTrue);
      expect(platform.openApkCalls, 1);
    });

    test('SHA-256 不匹配时删除安装包并抛 checksum 错误，不残留半成品', () async {
      final apkBytes = utf8.encode('tampered-apk');
      final adapter = FakeHttpClientAdapter()
        ..fallback = (req) {
          if (req.uri.path.endsWith('SHA256SUMS.txt')) {
            return FakeHttpClientAdapter.responseText(
              '${'0' * 64}  kimimi-client_0.3.10_android-arm64-v8a.apk\n',
            );
          }
          return ResponseBody.fromBytes(
            apkBytes,
            200,
            headers: <String, List<String>>{
              'content-type': <String>[
                'application/vnd.android.package-archive',
              ],
            },
          );
        };
      final service = AppUpdateService(
        dio: Dio()..httpClientAdapter = adapter,
        platform: _FakePlatform(),
      );
      final release = AppUpdateRelease.fromJson(_releaseJson());

      await expectLater(
        service.downloadApk(release: release, directoryOverride: tempDir.path),
        throwsA(
          isA<AppUpdateException>().having(
            (e) => e.kind,
            'kind',
            AppUpdateFailureKind.checksum,
          ),
        ),
      );
      expect(tempDir.listSync(), isEmpty);
    });

    test('未授予未知来源安装权限时先跳授权页不直接调起安装', () async {
      final platform = _FakePlatform()..installAllowed = false;
      final service = AppUpdateService(dio: Dio(), platform: platform);
      final apk = File('${tempDir.path}/a.apk')..writeAsStringSync('x');
      final outcome = await service.installApk(apk);
      expect(outcome.needsPermission, isTrue);
      expect(outcome.opened, isFalse);
      expect(platform.openSettingsCalls, 1);
      expect(platform.openApkCalls, 0);
    });
  });
}
