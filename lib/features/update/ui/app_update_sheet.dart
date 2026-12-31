import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/gentle_sheet.dart';
import '../../../app/ui/minimum_visible.dart';
import '../../../l10n/l10n.dart';
import '../application/app_update_controller.dart';
import '../data/app_update_service.dart';
import '../domain/app_update_models.dart';

Future<void> showAppUpdateSheet(
  BuildContext context, {
  required AppUpdateController controller,
}) async {
  if (controller.status != AppUpdateStatus.downloading &&
      controller.status != AppUpdateStatus.readyToInstall) {
    unawaited(controller.check(manual: true));
  }
  await showGentleSheet<void>(
    context,
    titleRow: Text(L10n.of(context).appUpdateTitle),
    child: AppUpdateSheetContent(controller: controller),
  );
}

class AppUpdateSheetContent extends StatelessWidget {
  const AppUpdateSheetContent({super.key, required this.controller});

  final AppUpdateController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final release = controller.release;
        final status = controller.status;
        final showFullError =
            status == AppUpdateStatus.error && release == null;
        final isCheckingOnly =
            status == AppUpdateStatus.checking && release == null;

        final children = <Widget>[];

        if (isCheckingOnly) {
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: MinimumVisible(
                visible: true,
                minVisible: const Duration(milliseconds: 250),
                child: Row(
                  key: const Key('app-update-checking-row'),
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      l10n.appUpdateChecking,
                      style: TextStyle(
                        fontSize: tokens.fontBase,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else if (showFullError) {
          children.add(_MessageBanner(text: l10n.appUpdateErrorNetwork));
          children.add(const SizedBox(height: 14));
        } else if (status == AppUpdateStatus.upToDate && release == null) {
          children.add(
            Text(
              l10n.appUpdateUpToDate,
              key: const Key('app-update-up-to-date-text'),
              style: TextStyle(
                fontSize: tokens.fontLg,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          );
          children.add(const SizedBox(height: 6));
          children.add(
            Text(
              l10n.appUpdateCurrentVersionLine(
                controller.currentVersion.isEmpty
                    ? '--'
                    : controller.currentVersion,
              ),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
          );
          children.add(const SizedBox(height: 14));
        } else if (release != null) {
          final apkAsset = release.apkAssetForAbis(const <String>['arm64-v8a']);
          final sizeLabel = formatPackageSize(apkAsset?.sizeBytes ?? 0);
          children.add(
            Text(
              l10n.appUpdateNewVersionBadge(release.version),
              key: const Key('app-update-new-version-title'),
              style: TextStyle(
                fontSize: tokens.fontLg,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          );
          children.add(const SizedBox(height: 4));
          children.add(
            Text(
              [
                l10n.appUpdateCurrentVersionLine(
                  controller.currentVersion.isEmpty
                      ? '--'
                      : controller.currentVersion,
                ),
                if (sizeLabel.isNotEmpty) l10n.appUpdateSizeLabel(sizeLabel),
              ].join('  ·  '),
              style: TextStyle(
                fontSize: tokens.fontXs,
                color: tokens.textSecondary,
              ),
            ),
          );
          children.add(const SizedBox(height: 14));

          if (status == AppUpdateStatus.downloading) {
            final percent = (controller.progress * 100).round().clamp(0, 100);
            children.add(
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  key: const Key('app-update-progress-bar'),
                  value: controller.progress > 0 ? controller.progress : null,
                  minHeight: 5,
                  backgroundColor: tokens.bgSurface,
                  valueColor: AlwaysStoppedAnimation<Color>(tokens.brand),
                ),
              ),
            );
            children.add(const SizedBox(height: 10));
            children.add(
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.appUpdateDownloadingProgress(percent),
                      key: const Key('app-update-progress-text'),
                      style: TextStyle(
                        fontSize: tokens.fontSm,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('app-update-cancel-download'),
                    onPressed: controller.cancelDownload,
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.textSecondary,
                    ),
                    child: Text(l10n.appUpdateCancelAction),
                  ),
                ],
              ),
            );
          } else if (status == AppUpdateStatus.readyToInstall) {
            if (controller.needsInstallPermission) {
              children.add(
                _MessageBanner(
                  key: const Key('app-update-permission-hint'),
                  text: l10n.appUpdateInstallPermissionHint,
                  isError: false,
                ),
              );
            } else {
              children.add(
                _MessageBanner(
                  key: const Key('app-update-ready-hint'),
                  text: l10n.appUpdateDownloadDoneHint,
                  isError: false,
                ),
              );
            }
            children.add(const SizedBox(height: 14));
          } else if (controller.errorKind != null) {
            children.add(
              _MessageBanner(
                key: const Key('app-update-error-banner'),
                text: _errorText(l10n, controller.errorKind!),
              ),
            );
            children.add(const SizedBox(height: 12));
          }

          if (status != AppUpdateStatus.downloading) {
            children.add(
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: Key(
                    status == AppUpdateStatus.readyToInstall
                        ? 'app-update-install-button'
                        : 'app-update-download-button',
                  ),
                  onPressed: () {
                    if (status == AppUpdateStatus.readyToInstall) {
                      unawaited(controller.install());
                    } else {
                      unawaited(controller.download());
                    }
                  },
                  child: Text(
                    status == AppUpdateStatus.readyToInstall
                        ? l10n.appUpdateReadyAction
                        : controller.errorKind != null
                        ? l10n.appUpdateRedownloadAction
                        : l10n.appUpdateDownloadAction,
                  ),
                ),
              ),
            );
            children.add(const SizedBox(height: 12));
            if (release.notes.trim().isNotEmpty) {
              children.add(_ReleaseNotesSection(notes: release.notes));
              children.add(const SizedBox(height: 4));
            }
          }
        }

        children.add(
          Center(
            child: TextButton(
              key: const Key('app-update-open-browser'),
              onPressed: () => unawaited(controller.openReleasePage()),
              style: TextButton.styleFrom(
                foregroundColor: tokens.textSecondary,
              ),
              child: Text(l10n.appUpdateOpenReleasePage),
            ),
          ),
        );
        if (showFullError) {
          children.insert(
            1,
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('app-update-retry-check-button'),
                  onPressed: () => unawaited(controller.check(manual: true)),
                  child: Text(l10n.commonRetry),
                ),
              ),
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }

  String _errorText(AppLocalizations l10n, AppUpdateFailureKind kind) {
    switch (kind) {
      case AppUpdateFailureKind.network:
        return l10n.appUpdateErrorNetwork;
      case AppUpdateFailureKind.download:
        return l10n.appUpdateErrorDownload;
      case AppUpdateFailureKind.checksum:
        return l10n.appUpdateErrorChecksum;
      case AppUpdateFailureKind.noApk:
        return l10n.appUpdateErrorNoApk;
      case AppUpdateFailureKind.install:
        return l10n.appUpdateErrorInstall;
    }
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({super.key, required this.text, this.isError = true});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final color = isError ? tokens.danger : tokens.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: isError
            ? tokens.danger.withValues(alpha: 0.08)
            : tokens.bgCanvas,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide.none,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: isError ? tokens.textPrimary : tokens.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReleaseNotesSection extends StatefulWidget {
  const _ReleaseNotesSection({required this.notes});

  final String notes;

  @override
  State<_ReleaseNotesSection> createState() => _ReleaseNotesSectionState();
}

class _ReleaseNotesSectionState extends State<_ReleaseNotesSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const Key('app-update-notes-toggle'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.appUpdateNotesLabel,
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: tokens.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: SingleChildScrollView(
              child: SelectionArea(
                child: Text(
                  cleanReleaseNotes(widget.notes),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String cleanReleaseNotes(String raw) {
  final out = <String>[];
  var blankRun = 0;
  for (final line in raw.split('\n')) {
    var text = line.trimRight();
    text = text.replaceAll(RegExp(r'^#{1,6}\s*'), '');
    text = text.replaceAll(RegExp(r'\[([^\]]+)\]\([^)]*\)'), r'$1');
    text = text.replaceAll('**', '').replaceAll('`', '');
    if (text.trim().isEmpty) {
      blankRun++;
      if (blankRun > 1) continue;
    } else {
      blankRun = 0;
    }
    out.add(text);
  }
  return out.join('\n').trim();
}
