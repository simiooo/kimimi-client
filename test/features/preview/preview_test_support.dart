import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:material_ui/material_ui.dart';

/// 1x1 PNG（透明/有效 PNG，供 Image.memory 解码测试使用）。
final Uint8List tinyPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class PreviewFetchCall {
  const PreviewFetchCall({
    required this.url,
    this.rangeStart,
    this.rangeEnd,
    this.ifNoneMatch,
  });

  final String url;
  final int? rangeStart;
  final int? rangeEnd;
  final String? ifNoneMatch;

  String? get rangeHeader {
    if (rangeStart == null) return null;
    if (rangeEnd == null) return 'bytes=$rangeStart-';
    return 'bytes=$rangeStart-$rangeEnd';
  }
}

class FakePreviewApiClient implements PreviewApiClient {
  final List<PreviewTargetModel> manifestTargets = <PreviewTargetModel>[];
  final List<PreviewFetchCall> fetchCalls = <PreviewFetchCall>[];

  Future<PreviewManifestModel> Function(
    PreviewTargetModel target,
    int callIndex,
  )?
  onManifest;

  Future<PreviewBytesResult> Function(PreviewFetchCall call, int callIndex)?
  onFetch;

  int get manifestCalls => manifestTargets.length;
  int get fetchCallsCount => fetchCalls.length;

  @override
  Future<PreviewManifestModel> createManifest(PreviewTargetModel target) async {
    manifestTargets.add(target);
    final handler = onManifest;
    if (handler == null) {
      throw StateError('FakePreviewApiClient.onManifest not configured');
    }
    return handler(target, manifestTargets.length - 1);
  }

  @override
  Future<PreviewBytesResult> fetchBytes(
    String artifactUrl, {
    int? rangeStart,
    int? rangeEnd,
    String? ifNoneMatch,
  }) async {
    final call = PreviewFetchCall(
      url: artifactUrl,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      ifNoneMatch: ifNoneMatch,
    );
    fetchCalls.add(call);
    final handler = onFetch;
    if (handler == null) {
      throw StateError('FakePreviewApiClient.onFetch not configured');
    }
    return handler(call, fetchCalls.length - 1);
  }
}

PreviewBytesResult bytesResult(
  String text, {
  int statusCode = 200,
  int? totalSize,
  String? etag,
  String? contentRange,
}) {
  return PreviewBytesResult(
    statusCode: statusCode,
    bytes: Uint8List.fromList(utf8.encode(text)),
    etag: etag,
    contentRange: contentRange,
    totalSize: totalSize,
  );
}

PreviewBytesResult rawBytesResult(
  Uint8List bytes, {
  int statusCode = 200,
  int? totalSize,
  String? etag,
  String? contentRange,
}) {
  return PreviewBytesResult(
    statusCode: statusCode,
    bytes: bytes,
    etag: etag,
    contentRange: contentRange,
    totalSize: totalSize,
  );
}

PreviewManifestModel textManifest({
  PreviewKind kind = PreviewKind.markdown,
  String textUrl = '/api/v1/preview/file?ticket=t1',
  int chunkSize = 1024 * 1024,
  int? totalBytes,
  int? loadedBytesCap,
  bool truncatedByCap = false,
  String etag = '"etag-1"',
  String? languageId,
  int? size,
  int maxLineChars = 2000,
  bool highlightEnabled = true,
  List<String>? modes,
  String renderer = 'builtin',
  bool supported = true,
  bool isBinary = false,
  PreviewUnsupportedModel? unsupported,
  PreviewConversionModel? conversion,
  PreviewArtifactUrlModel? download,
}) {
  final effectiveSize = size ?? totalBytes ?? 128;
  return PreviewManifestModel(
    kind: kind,
    renderer: renderer,
    mime: kind == PreviewKind.markdown ? 'text/markdown' : 'text/plain',
    size: effectiveSize,
    etag: etag,
    encoding: 'utf-8',
    languageId: languageId,
    isBinary: isBinary,
    supported: supported,
    unsupported: unsupported,
    modes:
        modes ??
        (kind == PreviewKind.markdown
            ? const <String>['rendered', 'source']
            : const <String>['source']),
    limits: PreviewLimitsModel(
      loadedBytesCap: loadedBytesCap ?? effectiveSize,
      totalBytes: totalBytes ?? effectiveSize,
      truncatedByCap: truncatedByCap,
      highlightEnabled: highlightEnabled,
      maxLineChars: maxLineChars,
    ),
    artifacts: PreviewArtifactsModel(
      text: PreviewTextArtifactModel(
        url: textUrl,
        chunkSize: chunkSize,
        totalBytes: totalBytes ?? effectiveSize,
        etag: etag,
      ),
      download: download,
    ),
    conversion: conversion,
  );
}

PreviewManifestModel imageManifest({
  String url = '/api/v1/preview/file?ticket=img1',
  String? originalUrl,
  String mime = 'image/png',
  int? width = 2,
  int? height = 2,
  int? size = 2048,
  String etag = '"img-etag-1"',
  String renderer = 'builtin',
  bool supported = true,
  String? name,
}) {
  return PreviewManifestModel(
    kind: PreviewKind.image,
    renderer: renderer,
    mime: mime,
    size: size,
    etag: etag,
    isBinary: true,
    supported: supported,
    modes: const <String>['image'],
    artifacts: PreviewArtifactsModel(
      imagePreview: PreviewArtifactUrlModel(
        url: url,
        mime: mime,
        etag: etag,
        size: size,
        width: width,
        height: height,
      ),
      imageOriginal: originalUrl == null
          ? null
          : PreviewArtifactUrlModel(url: originalUrl, mime: mime, etag: etag),
      download: PreviewArtifactUrlModel(url: url, mime: mime, etag: etag),
    ),
  );
}

PreviewManifestModel unsupportedManifest({
  PreviewKind kind = PreviewKind.officeDoc,
  String? message,
  PreviewSuggestedAction? suggestedAction = PreviewSuggestedAction.download,
  int size = 20480,
  String? mime =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  String? downloadUrl = '/api/v1/preview/file?ticket=dl1',
  PreviewConversionModel? conversion,
  String renderer = 'builtin',
  bool supported = false,
  String? rawKind,
}) {
  return PreviewManifestModel(
    kind: kind,
    rawKind: rawKind,
    renderer: renderer,
    mime: mime,
    size: size,
    isBinary: true,
    supported: supported,
    unsupported: PreviewUnsupportedModel(
      code: 'UNSUPPORTED_TYPE',
      message: message,
      suggestedAction: suggestedAction,
    ),
    conversion: conversion,
    artifacts: PreviewArtifactsModel(
      download: downloadUrl == null
          ? null
          : PreviewArtifactUrlModel(url: downloadUrl, mime: mime, size: size),
    ),
  );
}

Widget wrapPreview(Widget child) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Scaffold(body: child),
  );
}

Future<void> pumpPreviewFrames(
  WidgetTester tester, {
  int frames = 10,
  Duration step = const Duration(milliseconds: 10),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

void setTestViewSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
