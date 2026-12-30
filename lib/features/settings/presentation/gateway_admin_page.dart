import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/spring_segmented.dart';
import '../../../l10n/l10n.dart';
import '../data/admin_gateway_api.dart';
import 'admin_connections_tab.dart';
import 'admin_diagnostics_tab.dart';
import 'admin_events_queues_tab.dart';
import 'admin_overview_tab.dart';
import 'admin_process_tab.dart';

/// Gateway 管理与诊断中心（5 个 Tab：概览 / 进程 / 连接 / 事件与队列 / 诊断工具）。
///
/// 自动刷新 Timer 默认关闭（[autoRefreshInterval] == null）；提供时会在
/// dispose 取消。所有子 Tab 的轮询/定时器同样在 dispose 取消。
class GatewayAdminPage extends StatefulWidget {
  const GatewayAdminPage({
    super.key,
    required this.api,
    this.currentUserId,
    this.localConnId,
    this.autoLoad = true,
    this.autoRefreshInterval,
    this.saveBytesCallback,
    this.onToggleLiveDiag,
    this.sessionCandidates = const <String>[],
    this.initialTabIndex = 0,
  });

  final AdminGatewayApi api;
  final String? currentUserId;
  final String? localConnId;
  final bool autoLoad;

  /// 可选自动刷新周期；null 表示关闭自动刷新（测试默认手动刷新）。
  final Duration? autoRefreshInterval;

  final SaveDiagnosticBytesCallback? saveBytesCallback;
  final ValueChanged<bool>? onToggleLiveDiag;
  final List<String> sessionCandidates;
  final int initialTabIndex;

  @override
  State<GatewayAdminPage> createState() => _GatewayAdminPageState();
}

class _GatewayAdminPageState extends State<GatewayAdminPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  Timer? _autoRefreshTimer;
  int _refreshToken = 0;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
    _tabIndex = _tabController.index;
    _tabController.addListener(_onTabChanged);
    final interval = widget.autoRefreshInterval;
    if (interval != null && interval > Duration.zero) {
      _autoRefreshTimer = Timer.periodic(interval, (_) {
        if (!mounted) return;
        setState(() => _refreshToken++);
      });
    }
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!mounted) return;
    final next = _tabController.index;
    if (next == _tabIndex) return;
    setState(() => _tabIndex = next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      appBar: AppBar(
        backgroundColor: tokens.bgCanvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(l10n.settingsMaintenanceTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SpringSegmented<int>(
              height: 44,
              compact: true,
              options: <SegmentOption<int>>[
                SegmentOption<int>(
                  value: 0,
                  key: const ValueKey('admin-tab-overview'),
                  label: l10n.adminSegOverview,
                ),
                SegmentOption<int>(
                  value: 1,
                  key: const ValueKey('admin-tab-process'),
                  label: l10n.adminSegProcess,
                ),
                SegmentOption<int>(
                  value: 2,
                  key: const ValueKey('admin-tab-connections'),
                  label: l10n.adminSegConnections,
                ),
                SegmentOption<int>(
                  value: 3,
                  key: const ValueKey('admin-tab-events'),
                  label: l10n.adminSegEvents,
                ),
                SegmentOption<int>(
                  value: 4,
                  key: const ValueKey('admin-tab-diagnostics'),
                  label: l10n.adminSegDiagnostics,
                ),
              ],
              selected: _tabIndex,
              onChanged: (index) {
                if (_tabController.index != index) {
                  _tabController.animateTo(index);
                }
              },
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          AdminOverviewTab(
            api: widget.api,
            autoLoad: widget.autoLoad,
            refreshToken: _refreshToken,
          ),
          AdminProcessTab(
            api: widget.api,
            autoLoad: widget.autoLoad,
            refreshToken: _refreshToken,
          ),
          AdminConnectionsTab(
            api: widget.api,
            autoLoad: widget.autoLoad,
            refreshToken: _refreshToken,
            currentUserId: widget.currentUserId,
            localConnId: widget.localConnId,
          ),
          AdminEventsQueuesTab(
            api: widget.api,
            autoLoad: widget.autoLoad,
            refreshToken: _refreshToken,
          ),
          AdminDiagnosticsTab(
            api: widget.api,
            autoLoad: widget.autoLoad,
            refreshToken: _refreshToken,
            sessionCandidates: widget.sessionCandidates,
            saveBytesCallback: widget.saveBytesCallback,
            onToggleLiveDiag: widget.onToggleLiveDiag,
          ),
        ],
      ),
    );
  }
}
