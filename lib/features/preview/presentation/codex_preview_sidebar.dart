import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_icons.dart';
import '../../../app/theme/kimi_tokens.dart';
import '../../../l10n/l10n.dart';
import '../domain/preview_models.dart';
import '../state/preview_session_controller.dart';
import 'preview_image_view.dart';
import 'preview_markdown_view.dart';
import 'preview_renderer_registry.dart';
import 'preview_source_view.dart';
import 'preview_unsupported_card.dart';
import 'preview_widgets.dart';

typedef PreviewUrlCallback = void Function(String url);
typedef PreviewFileActionCallback = void Function(String url, String name);

/// Codex 风格引用资料预览侧边栏容器：
/// - 手机（屏宽 < 600）：全屏面板，顶部带关闭/返回按钮；
/// - 平板/桌面（>= 600）：右侧可拖拽调整宽度的侧边面板（[320, 720]）；
/// - 多 Tab 标签条 + 按 manifest kind 分发到 Markdown/图片/源码/占位/插件视图。
class CodexPreviewSidebar extends StatefulWidget {
  const CodexPreviewSidebar({
    super.key,
    required this.controller,
    this.onClose,
    this.onOpenExternalUrl,
    this.onDownloadFile,
    this.onOpenExternal,
    this.rendererRegistry,
    this.initialWidth = 420,
    this.minWidth = 320,
    this.maxWidth = 720,
    this.phoneBreakpoint = 600,
    this.autoLoad = true,
  });

  final PreviewSessionController controller;
  final VoidCallback? onClose;
  final PreviewUrlCallback? onOpenExternalUrl;
  final PreviewFileActionCallback? onDownloadFile;
  final PreviewFileActionCallback? onOpenExternal;
  final PreviewRendererRegistry? rendererRegistry;
  final double initialWidth;
  final double minWidth;
  final double maxWidth;
  final double phoneBreakpoint;
  final bool autoLoad;

  @override
  State<CodexPreviewSidebar> createState() => _CodexPreviewSidebarState();
}

class _CodexPreviewSidebarState extends State<CodexPreviewSidebar> {
  late double _panelWidth;

  @override
  void initState() {
    super.initState();
    _panelWidth = widget.initialWidth
        .clamp(widget.minWidth, widget.maxWidth)
        .toDouble();
    if (widget.autoLoad) {
      unawaited(_maybeAutoLoad());
    }
  }

  @override
  void didUpdateWidget(covariant CodexPreviewSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller) &&
        widget.autoLoad) {
      unawaited(_maybeAutoLoad());
    }
  }

  Future<void> _maybeAutoLoad() async {
    final controller = widget.controller;
    if (controller.isDisposed) return;
    final tab = controller.activeTab;
    if (tab == null) return;
    if (tab.manifest == null &&
        tab.error == null &&
        !tab.isLoadingManifest &&
        tab.inFlight == null) {
      await controller.load();
    }
  }

  void _resizeBy(double horizontalDelta) {
    final next = (_panelWidth - horizontalDelta)
        .clamp(widget.minWidth, widget.maxWidth)
        .toDouble();
    if (next == _panelWidth) return;
    setState(() {
      _panelWidth = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final media = MediaQuery.of(context);
            final isPhone = media.size.width < widget.phoneBreakpoint;
            final panel = _buildPanel(context, isPhone: isPhone);
            final availableWidth = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : media.size.width;
            final availableHeight = constraints.hasBoundedHeight
                ? constraints.maxHeight
                : media.size.height;
            if (isPhone) {
              return SizedBox(
                width: availableWidth,
                height: availableHeight,
                child: panel,
              );
            }
            final width = _panelWidth
                .clamp(widget.minWidth, widget.maxWidth)
                .toDouble();
            return SizedBox(
              height: availableHeight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  MouseRegion(
                    cursor: SystemMouseCursors.resizeColumn,
                    child: GestureDetector(
                      key: const ValueKey('preview-resize-handle'),
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragUpdate: (details) {
                        _resizeBy(details.delta.dx);
                      },
                      child: SizedBox(
                        width: 8,
                        child: Center(
                          child: Container(
                            width: 3,
                            height: 48,
                            decoration: BoxDecoration(
                              color: tokens.borderStrong,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    key: const ValueKey('preview-sidebar-panel'),
                    width: width,
                    child: panel,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPanel(BuildContext context, {required bool isPhone}) {
    final tokens = KimiTokens.of(context);
    final controller = widget.controller;
    final tabs = controller.tabs;
    final active = controller.activeTab;
    final imageTabs = <int>[
      for (var i = 0; i < tabs.length; i++)
        if (tabs[i].target.kind == PreviewKind.image) i,
    ];
    return Material(
      color: tokens.bgCanvas,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: tokens.borderSubtle)),
        ),
        child: Column(
          children: <Widget>[
            _buildHeader(context, tokens, active, isPhone: isPhone),
            _buildTabBar(context, tokens, tabs, controller.activeTabIndex),
            Expanded(child: _buildBody(context, tokens, active)),
            if (imageTabs.length > 1)
              _buildImageGalleryBar(context, tokens, tabs, imageTabs),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    KimiTokens tokens,
    PreviewTab? active, {
    required bool isPhone,
  }) {
    final controller = widget.controller;
    final l10n = L10n.of(context);
    final showClose = widget.onClose != null || isPhone;
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: tokens.bgCanvas,
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      padding: EdgeInsets.symmetric(horizontal: tokens.space1),
      child: Row(
        children: <Widget>[
          if (showClose)
            IconButton(
              key: const ValueKey('preview-close-button'),
              tooltip: l10n.commonClose,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              iconSize: 19,
              onPressed: () {
                final callback = widget.onClose;
                if (callback != null) {
                  callback();
                } else {
                  Navigator.maybePop(context);
                }
              },
              icon: Icon(
                widget.onClose == null && isPhone
                    ? KimiIcons.arrowLeft
                    : Icons.close,
                color: tokens.textSecondary,
              ),
            ),
          Expanded(
            child: Text(
              active?.displayNameFor(l10n) ?? l10n.prevFilePreview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: tokens.fontBase,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('preview-refresh-button'),
            tooltip: l10n.prevRefresh,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            iconSize: 17,
            onPressed: active == null
                ? null
                : () {
                    unawaited(controller.refresh());
                  },
            icon: Icon(KimiIcons.refreshCw, color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(
    BuildContext context,
    KimiTokens tokens,
    List<PreviewTab> tabs,
    int activeIndex,
  ) {
    final controller = widget.controller;
    final l10n = L10n.of(context);
    if (tabs.isEmpty) {
      return Container(
        height: 34,
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(horizontal: tokens.space3),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
        ),
        child: Text(
          l10n.prevNoFileOpen,
          style: TextStyle(color: tokens.textTertiary, fontSize: tokens.fontXs),
        ),
      );
    }
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: tokens.space1),
        itemCount: tabs.length,
        itemBuilder: (context, index) {
          final tab = tabs[index];
          final selected = index == activeIndex;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Material(
              color: selected ? tokens.bgElevated : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusSm),
                side: BorderSide(
                  color: selected ? tokens.borderStrong : Colors.transparent,
                ),
              ),
              child: InkWell(
                key: ValueKey('preview-tab-$index'),
                borderRadius: BorderRadius.circular(tokens.radiusSm),
                onTap: () => controller.activateTab(index),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, right: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        previewIconForKind(tab.target.kind),
                        size: 13,
                        color: selected ? tokens.brand : tokens.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                          tab.displayNameFor(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected
                                ? tokens.textPrimary
                                : tokens.textSecondary,
                            fontSize: tokens.fontXs,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (tab.target.line != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 3),
                          child: Text(
                            ':${tab.target.line}',
                            style: TextStyle(
                              color: selected
                                  ? tokens.brand
                                  : tokens.textTertiary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      IconButton(
                        key: ValueKey('preview-tab-close-$index'),
                        tooltip: l10n.prevCloseTab,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        iconSize: 13,
                        onPressed: () => controller.closeTab(index),
                        icon: Icon(Icons.close, color: tokens.textTertiary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, KimiTokens tokens, PreviewTab? tab) {
    final controller = widget.controller;
    final l10n = L10n.of(context);
    if (tab == null) {
      return Center(
        child: Text(
          l10n.prevNoFileOpen,
          style: TextStyle(color: tokens.textTertiary, fontSize: tokens.fontSm),
        ),
      );
    }
    if (tab.error != null) {
      final error = tab.error!;
      return PreviewErrorView(
        error: error,
        forbidden: error.code == 'preview_forbidden',
        onRetry: () {
          if (tab.manifest == null) {
            unawaited(controller.load(forceReload: true));
          } else {
            unawaited(controller.retryContent());
          }
        },
      );
    }
    final manifest = tab.manifest;
    if (manifest == null) {
      return const PreviewLoadingSkeleton();
    }
    final vs = tab.viewState;

    if (manifest.hasConversionInProgress) {
      return PreviewConversionCard(
        controller: controller,
        tab: tab,
        onDownloadFile: widget.onDownloadFile,
      );
    }
    if (manifest.conversion?.state == PreviewConversionState.failed &&
        manifest.supported) {
      return PreviewConversionCard(
        controller: controller,
        tab: tab,
        onDownloadFile: widget.onDownloadFile,
      );
    }
    if (manifest.supported && !manifest.isBuiltinRenderer) {
      final plugin = widget.rendererRegistry?.resolve(manifest);
      if (plugin != null) {
        return plugin.buildRenderer(
          context,
          PreviewRenderContext(
            controller: controller,
            target: tab.target,
            manifest: manifest,
            api: controller.api,
            onOpenExternalUrl: widget.onOpenExternalUrl,
            onDownloadFile: widget.onDownloadFile,
            onOpenExternal: widget.onOpenExternal,
          ),
        );
      }
      return PreviewUnsupportedCard(
        controller: controller,
        tab: tab,
        onDownloadFile: widget.onDownloadFile,
        onOpenExternal: widget.onOpenExternal,
        messageOverride: l10n.prevPluginMissing(manifest.renderer),
      );
    }
    if (manifest.shouldShowUnsupportedCard) {
      return PreviewUnsupportedCard(
        controller: controller,
        tab: tab,
        onDownloadFile: widget.onDownloadFile,
        onOpenExternal: widget.onOpenExternal,
      );
    }

    switch (manifest.kind) {
      case PreviewKind.markdown:
        if (vs.isLoadingContent && !vs.contentLoaded) {
          return PreviewLoadingSkeleton(label: l10n.prevLoadingMarkdown);
        }
        if (vs.isEmptyText) return const PreviewEmptyFilePlaceholder();
        return PreviewMarkdownView(
          key: ValueKey('preview-md-${tab.id}'),
          controller: controller,
          tab: tab,
          onOpenExternalUrl: widget.onOpenExternalUrl,
        );
      case PreviewKind.source:
        if (vs.isLoadingContent && !vs.contentLoaded) {
          return PreviewLoadingSkeleton(label: l10n.prevLoadingSource);
        }
        if (vs.isEmptyText) return const PreviewEmptyFilePlaceholder();
        return PreviewSourceView(
          key: ValueKey('preview-source-${tab.id}'),
          controller: controller,
          tab: tab,
        );
      case PreviewKind.image:
        return PreviewImageView(
          key: ValueKey('preview-image-${tab.id}'),
          controller: controller,
          tab: tab,
        );
      case PreviewKind.officeDoc:
      case PreviewKind.officeSheet:
      case PreviewKind.officeSlide:
      case PreviewKind.cadDrawing:
      case PreviewKind.pdf:
      case PreviewKind.unknown:
        return PreviewUnsupportedCard(
          controller: controller,
          tab: tab,
          onDownloadFile: widget.onDownloadFile,
          onOpenExternal: widget.onOpenExternal,
        );
    }
  }

  Widget _buildImageGalleryBar(
    BuildContext context,
    KimiTokens tokens,
    List<PreviewTab> tabs,
    List<int> imageTabIndexes,
  ) {
    final controller = widget.controller;
    final l10n = L10n.of(context);
    final activeIndex = controller.activeTabIndex;
    final position = imageTabIndexes.indexOf(activeIndex);
    final count = imageTabIndexes.length;
    void step(int delta) {
      if (position < 0) {
        controller.activateTab(imageTabIndexes.first);
        return;
      }
      final next = (position + delta + count) % count;
      controller.activateTab(imageTabIndexes[next]);
    }

    return Container(
      key: const ValueKey('preview-image-gallery'),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(top: BorderSide(color: tokens.borderSubtle)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: tokens.space2,
        vertical: tokens.space1,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                key: const ValueKey('preview-image-prev-button'),
                tooltip: l10n.prevPreviousImage,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                iconSize: 17,
                onPressed: () => step(-1),
                icon: Icon(Icons.chevron_left, color: tokens.textSecondary),
              ),
              Text(
                position >= 0 ? '${position + 1}/$count' : '1/$count',
                key: const ValueKey('preview-image-page-indicator'),
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: tokens.fontXs,
                ),
              ),
              IconButton(
                key: const ValueKey('preview-image-next-button'),
                tooltip: l10n.prevNextImage,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                iconSize: 17,
                onPressed: () => step(1),
                icon: Icon(Icons.chevron_right, color: tokens.textSecondary),
              ),
            ],
          ),
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: imageTabIndexes.length,
              separatorBuilder: (_, _) => SizedBox(width: tokens.space2),
              itemBuilder: (context, itemIndex) {
                final tabIndex = imageTabIndexes[itemIndex];
                final tab = tabs[tabIndex];
                final selected = tabIndex == activeIndex;
                final bytes = tab.viewState.imageBytes;
                return GestureDetector(
                  key: ValueKey('preview-image-thumb-$tabIndex'),
                  onTap: () => controller.activateTab(tabIndex),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: tokens.bgMuted,
                      borderRadius: BorderRadius.circular(tokens.radiusSm),
                      border: Border.all(
                        color: selected ? tokens.brand : tokens.borderSubtle,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: bytes != null && bytes.isNotEmpty
                        ? Image.memory(
                            bytes,
                            gaplessPlayback: true,
                            fit: BoxFit.cover,
                          )
                        : Icon(
                            Icons.image_outlined,
                            size: 20,
                            color: tokens.textTertiary,
                          ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 手机全屏预览页面外壳（MaterialPageRoute 页面），包含关闭/返回按钮。
class PreviewPage extends StatelessWidget {
  const PreviewPage({
    super.key,
    required this.controller,
    this.onClose,
    this.onOpenExternalUrl,
    this.onDownloadFile,
    this.onOpenExternal,
    this.rendererRegistry,
    this.autoLoad = true,
  });

  final PreviewSessionController controller;
  final VoidCallback? onClose;
  final PreviewUrlCallback? onOpenExternalUrl;
  final PreviewFileActionCallback? onDownloadFile;
  final PreviewFileActionCallback? onOpenExternal;
  final PreviewRendererRegistry? rendererRegistry;
  final bool autoLoad;

  static Route<void> route({
    required PreviewSessionController controller,
    VoidCallback? onClose,
    PreviewUrlCallback? onOpenExternalUrl,
    PreviewFileActionCallback? onDownloadFile,
    PreviewFileActionCallback? onOpenExternal,
    PreviewRendererRegistry? rendererRegistry,
    bool autoLoad = true,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) => PreviewPage(
        controller: controller,
        onClose: onClose,
        onOpenExternalUrl: onOpenExternalUrl,
        onDownloadFile: onDownloadFile,
        onOpenExternal: onOpenExternal,
        rendererRegistry: rendererRegistry,
        autoLoad: autoLoad,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      body: SafeArea(
        child: CodexPreviewSidebar(
          controller: controller,
          autoLoad: autoLoad,
          onClose:
              onClose ??
              () {
                Navigator.maybePop(context);
              },
          onOpenExternalUrl: onOpenExternalUrl,
          onDownloadFile: onDownloadFile,
          onOpenExternal: onOpenExternal,
          rendererRegistry: rendererRegistry,
        ),
      ),
    );
  }
}
