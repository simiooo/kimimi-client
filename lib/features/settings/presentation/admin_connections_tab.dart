import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/admin_gateway_api.dart';
import '../domain/settings_formatters.dart';
import 'admin_widgets.dart';

/// 连接台账 Tab：在线设备列表、lag 警示、订阅展开与远程踢下线。
class AdminConnectionsTab extends StatefulWidget {
  const AdminConnectionsTab({
    super.key,
    required this.api,
    this.autoLoad = true,
    this.refreshToken = 0,
    this.currentUserId,
    this.localConnId,
  });

  final AdminGatewayApi api;
  final bool autoLoad;
  final int refreshToken;
  final String? currentUserId;
  final String? localConnId;

  @override
  State<AdminConnectionsTab> createState() => _AdminConnectionsTabState();
}

class _AdminConnectionsTabState extends State<AdminConnectionsTab> {
  List<Map<String, dynamic>> _connections = const <Map<String, dynamic>>[];
  bool _loading = true;
  bool _forbidden = false;
  String? _error;
  final Set<String> _expanded = <String>{};
  String? _disconnectingId;

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      _load(showLoading: false);
    } else {
      _loading = false;
    }
  }

  @override
  void didUpdateWidget(covariant AdminConnectionsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken && widget.autoLoad) {
      _load(showLoading: false);
    }
  }

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await widget.api.connections();
      if (!mounted) return;
      setState(() {
        _connections = rows;
        _loading = false;
        _error = null;
        _forbidden = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _forbidden = isAdminForbiddenError(error);
        _error = describeAdminError(error);
      });
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDisconnect(
    String connId,
    String deviceName, {
    required bool isLocal,
  }) async {
    if (_disconnectingId != null) return;
    final l10n = L10n.of(context);
    var revokeTokens = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = KimiTokens.of(dialogContext);
        return StatefulBuilder(
          builder: (builderContext, setDialogState) {
            return AlertDialog(
              title: Text(
                isLocal
                    ? l10n.adminDisconnectLocalTitle
                    : l10n.adminDisconnectTitle,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.adminDisconnectBody(deviceName)),
                    if (isLocal) ...[
                      SizedBox(height: tokens.space2),
                      Container(
                        padding: EdgeInsets.all(tokens.space2),
                        decoration: BoxDecoration(
                          color: tokens.danger.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(tokens.radiusSm),
                          border: Border.all(
                            color: tokens.danger.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          l10n.adminDisconnectLocalWarning,
                          style: TextStyle(
                            fontSize: tokens.fontSm,
                            color: tokens.danger,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: tokens.space2),
                    CheckboxListTile(
                      key: const ValueKey('disconnect-revoke-checkbox'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: revokeTokens,
                      onChanged: (value) {
                        setDialogState(() => revokeTokens = value ?? false);
                      },
                      title: Text(l10n.adminDisconnectRevokeLabel),
                      subtitle: Text(l10n.adminDisconnectRevokeSubtitle),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const ValueKey('disconnect-cancel-button'),
                  onPressed: () => Navigator.of(builderContext).pop(false),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  key: const ValueKey('disconnect-confirm-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.danger,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(builderContext).pop(true),
                  child: Text(l10n.adminDisconnectAction),
                ),
              ],
            );
          },
        );
      },
    );
    if (!mounted || confirmed != true) return;
    if (_disconnectingId != null) return;
    setState(() => _disconnectingId = connId);
    try {
      await widget.api.disconnectConnection(
        connId,
        revokeRefreshTokens: revokeTokens,
      );
      if (!mounted) return;
      setState(() {
        _connections = _connections
            .where((row) => row['conn_id']?.toString() != connId)
            .toList(growable: false);
        _expanded.remove(connId);
        _disconnectingId = null;
      });
      _showSnack(
        revokeTokens
            ? L10n.of(context).adminDisconnectDoneRevoked
            : L10n.of(context).adminDisconnectDone,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _disconnectingId = null);
      final l10n = L10n.of(context);
      final message = isAdminForbiddenError(error)
          ? l10n.adminForbiddenTitle
          : l10n.adminDisconnectFailed(describeAdminError(error));
      _showSnack(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return AdminTabScrollBody(
        child: AdminErrorCard(
          message: _error!,
          forbidden: _forbidden,
          onRetry: () => _load(),
        ),
      );
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return AdminTabScrollBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.adminConnectionsTitle(_connections.length),
                  style: TextStyle(
                    fontSize: tokens.fontLg,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('connections-refresh-button'),
                onPressed: () => _load(),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(l10n.adminRefresh),
              ),
            ],
          ),
          SizedBox(height: tokens.space3),
          if (_connections.isEmpty)
            Container(
              padding: EdgeInsets.all(tokens.space5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tokens.bgElevated,
                borderRadius: BorderRadius.circular(tokens.radiusLg),
                border: Border.all(color: tokens.borderSubtle),
              ),
              child: Text(
                l10n.adminNoConnections,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textTertiary,
                ),
              ),
            )
          else
            for (final row in _connections) ...[
              _buildConnectionCard(tokens, l10n, row, nowMs),
              SizedBox(height: tokens.space3),
            ],
        ],
      ),
    );
  }

  Widget _buildConnectionCard(
    KimiTokens tokens,
    AppLocalizations l10n,
    Map<String, dynamic> row,
    int nowMs,
  ) {
    final connId = row['conn_id']?.toString() ?? '';
    final deviceName =
        (row['device_name']?.toString().trim().isNotEmpty ?? false)
        ? row['device_name'].toString()
        : l10n.adminUnknownDevice;
    final userId = row['user_id']?.toString() ?? '--';
    final remoteAddr = row['remote_addr']?.toString().trim().isNotEmpty == true
        ? row['remote_addr'].toString()
        : '--';
    final connectedAtMs = asJsonInt(row['connected_at_ms']);
    final connectedDuration = connectedAtMs == null
        ? '--'
        : formatDurationSec((nowMs - connectedAtMs) / 1000, l10n: l10n);
    final lag = asJsonInt(row['lag']);
    final rtt = asJsonInt(row['rtt_ms']);
    final subscriptionsRaw = row['subscriptions'];
    final subscriptions = subscriptionsRaw is List
        ? subscriptionsRaw
              .map((item) => item.toString())
              .toList(growable: false)
        : const <String>[];
    final isLocal = widget.localConnId != null && connId == widget.localConnId;
    final isCurrentUser =
        widget.currentUserId != null && userId == widget.currentUserId;
    final slowClient = lag != null && lag > 50;
    final expanded = _expanded.contains(connId);
    final disconnecting = _disconnectingId == connId;

    return Container(
      key: ValueKey('connection-card-$connId'),
      padding: EdgeInsets.all(tokens.space4),
      decoration: BoxDecoration(
        color: tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: tokens.space2,
                  runSpacing: tokens.space1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      deviceName,
                      style: TextStyle(
                        fontSize: tokens.fontBase,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (isLocal)
                      _Tag(
                        label: l10n.adminTagLocalConnection,
                        color: tokens.warning,
                      ),
                    if (isCurrentUser)
                      _Tag(
                        label: l10n.adminTagCurrentUser,
                        color: tokens.brand,
                      ),
                    if (slowClient)
                      _Tag(
                        label: l10n.adminTagSlowClient,
                        color: tokens.danger,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: ValueKey('disconnect-conn-$connId'),
                onPressed: (_disconnectingId != null)
                    ? null
                    : () => _confirmDisconnect(
                        connId,
                        deviceName,
                        isLocal: isLocal,
                      ),
                child: disconnecting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.adminDisconnectAction),
              ),
            ],
          ),
          SizedBox(height: tokens.space2),
          Wrap(
            spacing: tokens.space3,
            runSpacing: tokens.space1,
            children: [
              Text(
                l10n.adminUserLabel(userId),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminRemoteAddrLabel(remoteAddr),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminConnectedDuration(connectedDuration),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminLatencyValue(formatRtt(rtt)),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                l10n.adminBacklogFrames('${lag ?? '--'}'),
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: slowClient ? FontWeight.w600 : FontWeight.normal,
                  color: slowClient ? tokens.warning : tokens.textSecondary,
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.space2),
          InkWell(
            key: ValueKey('toggle-subscriptions-$connId'),
            onTap: () {
              setState(() {
                if (expanded) {
                  _expanded.remove(connId);
                } else {
                  _expanded.add(connId);
                }
              });
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: tokens.brand,
                ),
                SizedBox(width: tokens.space1),
                Text(
                  l10n.adminSubscriptionsTitle(subscriptions.length),
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w500,
                    color: tokens.brand,
                  ),
                ),
              ],
            ),
          ),
          if (expanded) ...[
            SizedBox(height: tokens.space2),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(tokens.space2),
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: BorderRadius.circular(tokens.radiusSm),
              ),
              child: subscriptions.isEmpty
                  ? Text(
                      l10n.adminNoSubscriptions,
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: tokens.textTertiary,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final sub in subscriptions)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1),
                            child: Text(
                              '• $sub',
                              style: TextStyle(
                                fontSize: tokens.fontXs,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
