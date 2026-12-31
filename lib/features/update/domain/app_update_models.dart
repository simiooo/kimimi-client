/// 应用更新领域模型与纯函数（版本比较、按 ABI 选包、SHA256SUMS 解析）。
library;

class AppUpdateAsset {
  const AppUpdateAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  factory AppUpdateAsset.fromJson(Map<String, dynamic> json) {
    return AppUpdateAsset(
      name: (json['name'] as String?)?.trim() ?? '',
      downloadUrl:
          (json['browser_download_url'] as String?)?.trim() ??
          (json['url'] as String?)?.trim() ??
          '',
      sizeBytes: (json['size'] as num?)?.toInt() ?? 0,
    );
  }

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

class AppUpdateRelease {
  const AppUpdateRelease({
    required this.version,
    required this.tagName,
    required this.releaseUrl,
    required this.notes,
    required this.assets,
  });

  factory AppUpdateRelease.fromJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] as String?)?.trim() ?? '';
    final rawAssets = json['assets'];
    final assets = <AppUpdateAsset>[
      if (rawAssets is List)
        for (final item in rawAssets)
          if (item is Map)
            AppUpdateAsset.fromJson(item.cast<String, dynamic>()),
    ];
    return AppUpdateRelease(
      version: normalizeAppVersion(tag),
      tagName: tag,
      releaseUrl: (json['html_url'] as String?)?.trim() ?? '',
      notes: (json['body'] as String?)?.trim() ?? '',
      assets: List<AppUpdateAsset>.unmodifiable(assets),
    );
  }

  final String version;
  final String tagName;
  final String releaseUrl;
  final String notes;
  final List<AppUpdateAsset> assets;

  AppUpdateAsset? apkAssetForAbis(List<String> abis) =>
      pickAndroidApkAsset(assets, abis);

  AppUpdateAsset? get checksumAsset {
    for (final asset in assets) {
      if (asset.name.toUpperCase() == 'SHA256SUMS.TXT' &&
          asset.downloadUrl.isNotEmpty) {
        return asset;
      }
    }
    return null;
  }
}

String normalizeAppVersion(String raw) {
  var s = raw.trim();
  if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
  final plus = s.indexOf('+');
  if (plus >= 0) s = s.substring(0, plus);
  return s;
}

/// 返回正数表示 [a] 比 [b] 新；0 相等；负数表示更旧。
/// 比较数字主版本段后比较预发布段（正式版高于同号预发布版，如 0.4.0 > 0.4.0-alpha.1）。
int compareAppVersions(String a, String b) {
  final na = normalizeAppVersion(a);
  final nb = normalizeAppVersion(b);
  final partsA = _splitCoreAndPre(na);
  final partsB = _splitCoreAndPre(nb);
  final coreA = _parseCoreSegments(partsA.$1);
  final coreB = _parseCoreSegments(partsB.$1);
  final len = coreA.length > coreB.length ? coreA.length : coreB.length;
  for (var i = 0; i < len; i++) {
    final va = i < coreA.length ? coreA[i] : 0;
    final vb = i < coreB.length ? coreB[i] : 0;
    if (va != vb) return va > vb ? 1 : -1;
  }
  final preA = partsA.$2;
  final preB = partsB.$2;
  if (preA == null && preB == null) return 0;
  if (preA == null) return 1;
  if (preB == null) return -1;
  final segA = preA.split(RegExp(r'[.\-]'));
  final segB = preB.split(RegExp(r'[.\-]'));
  final segLen = segA.length > segB.length ? segA.length : segB.length;
  for (var i = 0; i < segLen; i++) {
    if (i >= segA.length) return -1;
    if (i >= segB.length) return 1;
    final x = segA[i];
    final y = segB[i];
    if (x == y) continue;
    final ix = int.tryParse(x);
    final iy = int.tryParse(y);
    if (ix != null && iy != null) {
      if (ix != iy) return ix > iy ? 1 : -1;
    } else if (ix != null) {
      return -1;
    } else if (iy != null) {
      return 1;
    } else {
      return x.compareTo(y) > 0 ? 1 : -1;
    }
  }
  return 0;
}

(String, String?) _splitCoreAndPre(String s) {
  final dash = s.indexOf('-');
  if (dash < 0) return (s, null);
  return (s.substring(0, dash), s.substring(dash + 1));
}

List<int> _parseCoreSegments(String core) =>
    core.split('.').map((part) => int.tryParse(part.trim()) ?? 0).toList();

/// 按设备 ABI 优先级选择 Release 中对应的 APK（排除非本项目的同名后缀文件）。
AppUpdateAsset? pickAndroidApkAsset(
  List<AppUpdateAsset> assets,
  List<String> abis,
) {
  const supportedOrder = <String>['arm64-v8a', 'armeabi-v7a', 'x86_64'];
  final orderedAbis = <String>[];
  for (final abi in abis) {
    if (supportedOrder.contains(abi) && !orderedAbis.contains(abi)) {
      orderedAbis.add(abi);
    }
  }
  for (final abi in supportedOrder) {
    if (!orderedAbis.contains(abi)) orderedAbis.add(abi);
  }
  for (final abi in orderedAbis) {
    final suffix = '_android-$abi.apk';
    for (final asset in assets) {
      if (asset.downloadUrl.isEmpty || !asset.name.endsWith(suffix)) continue;
      if (!asset.name.startsWith('kimimi-client_')) continue;
      return asset;
    }
  }
  return null;
}

/// 解析 sha256sum 输出（兼容空格与 `*` 分隔、CRLF），找不到返回 null。
String? findChecksumForFile(String checksumContent, String fileName) {
  for (final rawLine in checksumContent.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final match = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$').firstMatch(line);
    if (match == null) continue;
    final target = match.group(2)!.trim().replaceAll('\\', '/');
    final baseName = target.contains('/')
        ? target.substring(target.lastIndexOf('/') + 1)
        : target;
    if (baseName == fileName) return match.group(1)!.toLowerCase();
  }
  return null;
}

String formatPackageSize(int bytes) {
  if (bytes <= 0) return '';
  final mb = bytes / (1024 * 1024);
  if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
  final kb = bytes / 1024;
  return '${kb.toStringAsFixed(0)} KB';
}
