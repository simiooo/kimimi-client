import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../data/admin_gateway_api.dart';
import '../domain/settings_formatters.dart';
import 'admin_widgets.dart';

/// 概览 Tab：Gateway 版本、各聚合指标与进程健康摘要三探针。
class AdminOverviewTab extends StatefulWidget {
  const AdminOverviewTab({
    super.key,
    required this.api,
    this.autoLoad = true,
    this.refreshToken = 0,
  });

  final AdminGatewayApi api;
  final bool autoLoad;
  final int refreshToken;

  @override
  State<AdminOverviewTab> createState() => _AdminOverviewTabState();
}

class _AdminOverviewTabState extends State<AdminOverviewTab> {
  bool _loading = true;
  bool _forbidden = false;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      _load();
    } else {
      _loading = false;
    }
  }

  @override
  void didUpdateWidget(covariant AdminOverviewTab oldWidget) {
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
      final data = await widget.api.overview();
      if (!mounted) return;
      setState(() {
        _data = data;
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

  @override
  Widget build(BuildContext context) {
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
    final data = _data ?? const <String, dynamic>{};
    final gateway = asJsonMap(data['gateway']);
    final process = asJsonMap(data['process']);
    final version = gateway['version']?.toString();
    final uptimeSec =
        asJsonNum(gateway['uptime_sec']) ?? asJsonNum(process['uptime_sec']);
    final onlineClients = asJsonInt(data['online_clients']);
    final outboxBacklog = asJsonInt(data['outbox_backlog']);
    final outboxFailed = asJsonInt(data['outbox_failed']);
    final dbSizeMb = asJsonNum(data['db_size_mb']);
    final cacheSizeMb = asJsonNum(data['cache_size_mb']);
    final diskAvailableMb = asJsonNum(data['disk_available_mb']);

    final entries = <AdminStatEntry>[
      AdminStatEntry(
        label: 'Gateway 版本',
        value: (version == null || version.isEmpty) ? '--' : version,
      ),
      AdminStatEntry(label: '运行时长', value: formatDurationSec(uptimeSec)),
      AdminStatEntry(
        label: '在线连接数',
        value: onlineClients == null ? '--' : '$onlineClients',
      ),
      AdminStatEntry(
        label: '未投递消息积压',
        value: outboxBacklog == null ? '--' : '$outboxBacklog',
      ),
      AdminStatEntry(
        label: '投递失败数',
        value: outboxFailed == null ? '--' : '$outboxFailed',
        danger: outboxFailed != null && outboxFailed > 0,
      ),
      AdminStatEntry(label: '数据库大小', value: formatMb(dbSizeMb)),
      if (cacheSizeMb != null)
        AdminStatEntry(label: '缓存大小', value: formatMb(cacheSizeMb)),
      if (diskAvailableMb != null)
        AdminStatEntry(label: '磁盘可用', value: formatMb(diskAvailableMb)),
    ];

    final tokens = KimiTokens.of(context);
    return AdminTabScrollBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            title: 'Gateway 指标',
            icon: Icons.dashboard_outlined,
            child: AdminStatsGrid(entries: entries),
          ),
          SizedBox(height: tokens.space4),
          _ProcessHealthCard(process: process),
        ],
      ),
    );
  }
}

class _ProcessHealthCard extends StatelessWidget {
  const _ProcessHealthCard({required this.process});

  final Map<String, dynamic> process;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final state = process['state']?.toString();
    final mode = process['mode']?.toString();
    final pid = process['pid'];
    final probes = asJsonMap(process['probes']);
    final startup = asJsonMap(probes['startup'])['state']?.toString();
    final liveness = asJsonMap(probes['liveness'])['state']?.toString();
    final readiness = asJsonMap(probes['readiness'])['state']?.toString();
    final upstream = asJsonMap(process['upstream']);
    final wsConnected = upstream['ws_connected'];

    return AdminSectionCard(
      title: '进程健康',
      icon: Icons.health_and_safety_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: tokens.space4,
            runSpacing: tokens.space2,
            children: [
              _InfoPair(
                label: '状态',
                value: processStateLabel(state),
                valueKey: const ValueKey('overview-process-state'),
              ),
              _InfoPair(label: '模式', value: processModeLabel(mode)),
              _InfoPair(
                label: 'PID',
                value: (pid == null || pid.toString().isEmpty)
                    ? '--'
                    : pid.toString(),
              ),
              if (wsConnected is bool)
                _InfoPair(label: '上游 WS', value: wsConnected ? '已连接' : '未连接'),
            ],
          ),
          SizedBox(height: tokens.space3),
          Wrap(
            spacing: tokens.space2,
            runSpacing: tokens.space2,
            children: [
              AdminProbeBadge(name: 'Startup', state: startup),
              AdminProbeBadge(name: 'Liveness', state: liveness),
              AdminProbeBadge(name: 'Readiness', state: readiness),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoPair extends StatelessWidget {
  const _InfoPair({required this.label, required this.value, this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Text(
      '$label：$value',
      key: valueKey,
      style: TextStyle(
        fontSize: tokens.fontSm,
        color: tokens.textPrimary,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
