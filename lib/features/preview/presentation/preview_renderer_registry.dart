import 'package:material_ui/material_ui.dart';

import '../data/preview_api_client.dart';
import '../domain/preview_models.dart';
import '../state/preview_session_controller.dart';

/// 插件渲染时拿到的上下文：Manifest、当前视图状态、API 客户端与宿主回调。
class PreviewRenderContext {
  const PreviewRenderContext({
    required this.controller,
    required this.target,
    required this.manifest,
    required this.api,
    this.onOpenExternalUrl,
    this.onDownloadFile,
    this.onOpenExternal,
  });

  final PreviewSessionController controller;
  final PreviewTargetModel target;
  final PreviewManifestModel manifest;
  final PreviewApiClient api;
  final ValueChanged<String>? onOpenExternalUrl;
  final void Function(String url, String name)? onDownloadFile;
  final void Function(String url, String name)? onOpenExternal;
}

/// 未来 Office/CAD/PDF 渲染插件接口：宿主只新增一个实现注册到
/// [PreviewRendererRegistry]，侧边栏容器/Tab/状态机/下载兜底全部复用。
abstract interface class PreviewRendererPlugin {
  /// 与 `PreviewManifest.renderer` 对应，例如 `plugin:office`。
  String get id;

  /// 支持的 `PreviewKind` wire 名称列表（如 `['office_doc','office_sheet']`）。
  /// 为空表示不限制 kind。
  List<String> get supportedKinds;

  Widget buildRenderer(
    BuildContext context,
    PreviewRenderContext renderContext,
  );
}

/// 渲染插件注册表：按 `manifest.renderer` 精确匹配并校验 kind。
class PreviewRendererRegistry {
  PreviewRendererRegistry({
    Iterable<PreviewRendererPlugin> plugins = const [],
  }) {
    for (final plugin in plugins) {
      register(plugin);
    }
  }

  final Map<String, PreviewRendererPlugin> _plugins =
      <String, PreviewRendererPlugin>{};

  void register(PreviewRendererPlugin plugin) {
    _plugins[plugin.id] = plugin;
  }

  void unregister(String id) {
    _plugins.remove(id);
  }

  PreviewRendererPlugin? findById(String id) => _plugins[id];

  Iterable<PreviewRendererPlugin> get plugins => _plugins.values;

  PreviewRendererPlugin? resolve(PreviewManifestModel manifest) {
    if (manifest.isBuiltinRenderer) return null;
    final plugin = _plugins[manifest.renderer];
    if (plugin == null) return null;
    if (plugin.supportedKinds.isNotEmpty &&
        !plugin.supportedKinds.contains(manifest.kindWireName)) {
      return null;
    }
    return plugin;
  }
}
