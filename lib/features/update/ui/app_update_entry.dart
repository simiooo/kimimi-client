import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../application/app_update_controller.dart';
import 'app_update_sheet.dart';

/// 设置页底部版本号入口：保留原版本号样式与 key，附带状态文案，点击进入更新弹窗。
/// 下载在后台进行，关闭弹窗后切回设置页也能看到实时进度或「立即安装」状态。
class AppUpdateEntry extends StatefulWidget {
  const AppUpdateEntry({super.key, required this.appVersion, this.controller});

  final String appVersion;
  final AppUpdateController? controller;

  @override
  State<AppUpdateEntry> createState() => _AppUpdateEntryState();
}

class _AppUpdateEntryState extends State<AppUpdateEntry>
    with WidgetsBindingObserver {
  AppUpdateController? _owned;
  AppUpdateController get _controller => widget.controller ?? _owned!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _owned = AppUpdateController();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant AppUpdateEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _owned?.dispose();
      _owned = widget.controller == null ? AppUpdateController() : null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.resumePendingInstallIfAllowed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _owned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final status = _controller.status;
        final String statusLabel;
        final statusColor =
            status == AppUpdateStatus.available ||
                status == AppUpdateStatus.readyToInstall
            ? tokens.textPrimary
            : tokens.textSecondary;
        final statusWeight =
            status == AppUpdateStatus.available ||
                status == AppUpdateStatus.readyToInstall
            ? FontWeight.w600
            : FontWeight.w400;

        switch (status) {
          case AppUpdateStatus.available:
            statusLabel = l10n.appUpdateNewVersionBadge(
              _controller.release?.version ?? '',
            );
          case AppUpdateStatus.downloading:
            statusLabel = l10n.appUpdateDownloadingFooter(
              (_controller.progress * 100).round().clamp(0, 100),
            );
          case AppUpdateStatus.readyToInstall:
            statusLabel = l10n.appUpdateReadyAction;
          case AppUpdateStatus.checking:
            statusLabel = l10n.appUpdateChecking;
          case AppUpdateStatus.idle:
          case AppUpdateStatus.upToDate:
          case AppUpdateStatus.error:
            statusLabel = l10n.appUpdateCheckAction;
        }

        return Center(
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const Key('app-update-entry-tap'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => showAppUpdateSheet(context, controller: _controller),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.settingsVersionLabel(widget.appVersion),
                        key: const ValueKey('settings-version-label'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: tokens.fontXs,
                          color: tokens.textTertiary,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        ' · $statusLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: tokens.fontXs,
                          fontWeight: statusWeight,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
