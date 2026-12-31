import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../core/api/exceptions.dart';
import '../../../l10n/l10n.dart';
import '../data/admin_gateway_api.dart';
import 'admin_widgets.dart';

/// 管理后台概览页「版本更新」卡片：检查更新、二次确认、轮询更新进度并容忍重启断连。
class AdminUpdateCard extends StatefulWidget {
  const AdminUpdateCard({
    super.key,
    required this.api,
    this.onUpdated,
    this.pollInterval = const Duration(milliseconds: 1500),
    this.pollTimeout = const Duration(seconds: 120),
  });

  final AdminGatewayApi api;
  final VoidCallback? onUpdated;
  final Duration pollInterval;
  final Duration pollTimeout;

  @override
  State<AdminUpdateCard> createState() => _AdminUpdateCardState();
}

class _AdminUpdateCardState extends State<AdminUpdateCard> {
  bool _loading = true;
  String? _loadError;
  Map<String, dynamic> _status = const <String, dynamic>{};
  Map<String, dynamic>? _checkResult;
  bool _checking = false;
  bool _updating = false;
  bool _sawNetworkDrop = false;
  String? _actionError;
  Timer? _pollTimer;
  bool _pollInFlight = false;
  DateTime _pollDeadline = DateTime.fromMillisecondsSinceEpoch(0);
  int _applyStartedAtMs = 0;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _generation++;
    _pollTimer?.cancel();
    super.dispose();
  }

  String get _currentVersion {
    final v = _status['current_version']?.toString() ?? '';
    return v.isEmpty ? '--' : v;
  }

  bool get _supervised => _status['supervised'] == true;

  String get _statusState => _status['state']?.toString() ?? 'idle';

  bool get _canApply {
    if (_updating || _checking || !_supervised) return false;
    final latest = _checkResult?['latest_version']?.toString() ?? '';
    if (latest.isEmpty) return false;
    if (_checkResult?['update_available'] == true) return true;
    return latest != _currentVersion &&
        _checkResult?['platform_supported'] != false;
  }

  Future<void> _loadInitial() async {
    try {
      final status = await widget.api.selfUpdateStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
        _loadError = null;
      });
      final st = status['state']?.toString();
      final updatedAt = (status['updated_at_ms'] as num?)?.toInt() ?? 0;
      final ageMs = DateTime.now().millisecondsSinceEpoch - updatedAt;
      if ((st == 'queued' || st == 'applying') &&
          ageMs >= 0 &&
          ageMs < 900000) {
        _beginPolling((status['started_at_ms'] as num?)?.toInt() ?? 0);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _check() async {
    if (_checking || _updating) return;
    setState(() {
      _checking = true;
      _actionError = null;
    });
    try {
      final res = await widget.api.checkSelfUpdate();
      if (!mounted) return;
      setState(() {
        _checkResult = res;
        _checking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _actionError = describeAdminError(e);
      });
    }
  }

  Future<void> _confirmAndApply() async {
    if (!_canApply) return;
    final l10n = L10n.of(context);
    final target = _checkResult?['latest_version']?.toString() ?? 'latest';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.adminUpdateConfirmTitle),
        content: Text(l10n.adminUpdateConfirmBody(target)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('admin-update-confirm-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.adminUpdateConfirmAction),
          ),
        ],
      ),
      useRootNavigator: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _updating = true;
      _sawNetworkDrop = false;
      _actionError = null;
      _status = <String, dynamic>{..._status, 'state': 'queued'};
    });

    try {
      final res = await widget.api.applySelfUpdate(version: 'latest');
      if (!mounted) return;
      final startedAt = (res['started_at_ms'] as num?)?.toInt() ?? 0;
      setState(() {
        _status = <String, dynamic>{..._status, ...res};
      });
      _beginPolling(startedAt);
    } catch (e) {
      if (!mounted) return;
      final reason = e is GatewayApiException ? e.reason : null;
      setState(() {
        _updating = false;
        _actionError = reason == 'SUPERVISOR_REQUIRED'
            ? L10n.of(context).adminUpdateSupervisedRequiredBody
            : describeAdminError(e);
        if (reason == 'SUPERVISOR_REQUIRED') {
          _status = <String, dynamic>{..._status, 'supervised': false};
        }
      });
      _loadInitialStatusOnly();
    }
  }

  Future<void> _loadInitialStatusOnly() async {
    try {
      final status = await widget.api.selfUpdateStatus();
      if (!mounted || _updating) return;
      setState(() => _status = status);
    } catch (_) {
      // 忽略后台状态刷新失败，保留已有界面状态。
    }
  }

  void _beginPolling(int startedAtMs) {
    _pollTimer?.cancel();
    final generation = ++_generation;
    _applyStartedAtMs = startedAtMs;
    _pollDeadline = DateTime.now().add(widget.pollTimeout);
    setState(() {
      _updating = true;
      _sawNetworkDrop = false;
    });
    _pollTimer = Timer.periodic(widget.pollInterval, (_) {
      _pollOnce(generation);
    });
  }

  Future<void> _pollOnce(int generation) async {
    if (_pollInFlight || generation != _generation || !mounted) return;
    if (DateTime.now().isAfter(_pollDeadline)) {
      _pollTimer?.cancel();
      setState(() {
        _updating = false;
        _actionError = L10n.of(context).adminUpdateTimedOut;
      });
      return;
    }
    _pollInFlight = true;
    try {
      final status = await widget.api.selfUpdateStatus();
      if (!mounted || generation != _generation) return;
      final startedAt = (status['started_at_ms'] as num?)?.toInt() ?? 0;
      final state = status['state']?.toString() ?? '';
      final fresh = _applyStartedAtMs == 0 || startedAt >= _applyStartedAtMs;
      final isTerminal =
          state == 'succeeded' || state == 'rolled_back' || state == 'failed';
      setState(() {
        _status = status;
        _sawNetworkDrop = false;
      });
      if (fresh && isTerminal) {
        _pollTimer?.cancel();
        setState(() {
          _updating = false;
          _sawNetworkDrop = false;
          if (state == 'succeeded') {
            final cur = status['current_version']?.toString();
            final next = (cur != null && cur.isNotEmpty)
                ? cur
                : status['to_version']?.toString();
            if (next != null && next.isNotEmpty) {
              _checkResult = <String, dynamic>{
                'current_version': next,
                'latest_version': next,
                'update_available': false,
                'platform_supported': true,
              };
            }
          }
        });
        if (state == 'succeeded' || state == 'rolled_back') {
          widget.onUpdated?.call();
        }
      }
    } catch (e) {
      if (!mounted || generation != _generation) return;
      final transient = e is GatewayApiException
          ? (e.isTransientNetworkFailure ||
                e.httpStatus == 502 ||
                e.httpStatus == 503 ||
                e.httpStatus == 504 ||
                e.httpStatus == 429)
          : true;
      setState(() {
        if (transient) {
          _sawNetworkDrop = true;
        }
      });
    } finally {
      _pollInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);

    Widget body;
    if (_loading) {
      body = const SizedBox(
        height: 40,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (_loadError != null && _status.isEmpty) {
      body = Row(
        children: [
          Expanded(
            child: Text(
              l10n.adminUpdateLoadFailed,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
          ),
          IconButton(
            onPressed: _loadInitial,
            icon: const Icon(Icons.refresh, size: 20),
          ),
        ],
      );
    } else if (!_supervised) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adminUpdateSupervisedRequiredTitle,
            style: TextStyle(
              fontSize: tokens.fontLg,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          SizedBox(height: tokens.space2),
          Text(
            l10n.adminUpdateSupervisedRequiredBody,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space3),
          Container(
            key: const ValueKey('admin-update-supervised-hint'),
            padding: EdgeInsets.symmetric(
              horizontal: tokens.space3,
              vertical: tokens.space2,
            ),
            decoration: BoxDecoration(
              color: tokens.bgCanvas,
              borderRadius: BorderRadius.circular(tokens.radiusMd),
            ),
            child: const SelectableText(
              'kimimi-gateway supervise',
              style: TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adminUpdateCurrentVersion(_currentVersion),
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space3),
          ..._buildStatusLines(context),
          if (_actionError != null) ...[
            SizedBox(height: tokens.space2),
            Text(
              _actionError!,
              style: TextStyle(fontSize: tokens.fontSm, color: tokens.danger),
            ),
          ],
          SizedBox(height: tokens.space3),
          Wrap(
            spacing: tokens.space2,
            runSpacing: tokens.space2,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('admin-update-check-button'),
                onPressed: (_checking || _updating) ? null : _check,
                icon: _checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 18),
                label: Text(
                  _checking
                      ? l10n.adminUpdateChecking
                      : l10n.adminUpdateCheckButton,
                ),
              ),
              if (_canApply || _updating)
                FilledButton.icon(
                  key: const ValueKey('admin-update-apply-button'),
                  onPressed: _canApply ? _confirmAndApply : null,
                  icon: const Icon(Icons.system_update_alt, size: 18),
                  label: Text(l10n.adminUpdateApplyButton),
                ),
            ],
          ),
        ],
      );
    }

    return AdminSectionCard(
      title: l10n.adminUpdateTitle,
      icon: Icons.system_update_alt_outlined,
      child: body,
    );
  }

  List<Widget> _buildStatusLines(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    final detail = _status['detail']?.toString() ?? '';

    if (_updating ||
        _statusState == 'queued' ||
        (_statusState == 'applying' && _updating)) {
      return [
        Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: tokens.space2),
            Expanded(
              child: Text(
                l10n.adminUpdateApplying,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textPrimary,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: tokens.space2),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 3,
            backgroundColor: tokens.bgCanvas,
          ),
        ),
        if (_sawNetworkDrop) ...[
          SizedBox(height: tokens.space2),
          Text(
            l10n.adminUpdatePollingReconnectHint,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ];
    }

    if (_statusState == 'succeeded') {
      return [
        _StatusRow(
          icon: Icons.check_circle_outline,
          color: tokens.brand,
          text: l10n.adminUpdateSucceeded(_currentVersion),
        ),
      ];
    }

    if (_statusState == 'rolled_back') {
      final from = _status['from_version']?.toString();
      final ver = (from != null && from.isNotEmpty) ? from : _currentVersion;
      return [
        _StatusRow(
          icon: Icons.history,
          color: tokens.warning,
          text: l10n.adminUpdateRolledBack(ver),
        ),
        if (detail.isNotEmpty) ...[
          SizedBox(height: tokens.space2),
          Text(
            l10n.adminUpdateDetailLabel(detail),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ];
    }

    if (_statusState == 'failed') {
      return [
        _StatusRow(
          icon: Icons.error_outline,
          color: tokens.danger,
          text: l10n.adminUpdateFailed,
        ),
        if (detail.isNotEmpty) ...[
          SizedBox(height: tokens.space2),
          Text(
            l10n.adminUpdateDetailLabel(detail),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ];
    }

    final res = _checkResult;
    if (res != null) {
      final latest = res['latest_version']?.toString() ?? '';
      if (res['platform_supported'] == false) {
        return [
          _StatusRow(
            icon: Icons.info_outline,
            color: tokens.textSecondary,
            text: l10n.adminUpdatePlatformUnsupported,
          ),
        ];
      }
      if (res['update_available'] == true ||
          (latest.isNotEmpty && latest != _currentVersion)) {
        return [
          _StatusRow(
            icon: Icons.arrow_circle_up_outlined,
            color: tokens.brand,
            text: l10n.adminUpdateAvailable(latest),
          ),
        ];
      }
      return [
        _StatusRow(
          icon: Icons.check_circle_outline,
          color: tokens.textSecondary,
          text: l10n.adminUpdateUpToDate,
        ),
      ];
    }
    return const <Widget>[];
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }
}
