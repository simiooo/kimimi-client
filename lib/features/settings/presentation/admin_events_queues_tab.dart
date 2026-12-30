import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/admin_gateway_api.dart';
import '../domain/settings_formatters.dart';
import 'admin_widgets.dart';

/// 治理事件与 River 队列 Tab：事件分页时间线 + 各队列统计 + 失败任务重试。
class AdminEventsQueuesTab extends StatefulWidget {
  const AdminEventsQueuesTab({
    super.key,
    required this.api,
    this.autoLoad = true,
    this.refreshToken = 0,
  });

  final AdminGatewayApi api;
  final bool autoLoad;
  final int refreshToken;

  @override
  State<AdminEventsQueuesTab> createState() => _AdminEventsQueuesTabState();
}

class _AdminEventsQueuesTabState extends State<AdminEventsQueuesTab> {
  List<Map<String, dynamic>> _events = const <Map<String, dynamic>>[];
  int? _eventsNextBeforeId;
  bool _eventsLoading = true;
  bool _eventsForbidden = false;
  String? _eventsError;
  bool _loadingMoreEvents = false;

  List<Map<String, dynamic>> _queues = const <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _failedJobs = const <Map<String, dynamic>>[];
  bool _queuesLoading = true;
  bool _queuesForbidden = false;
  String? _queuesError;
  final Set<String> _expandedArgs = <String>{};
  final Set<String> _retryingJobs = <String>{};

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      _loadEvents(showLoading: false);
      _loadQueues(showLoading: false);
    } else {
      _eventsLoading = false;
      _queuesLoading = false;
    }
  }

  @override
  void didUpdateWidget(covariant AdminEventsQueuesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken && widget.autoLoad) {
      _loadEvents(showLoading: false);
      _loadQueues(showLoading: false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadAll() async {
    await Future.wait<void>(<Future<void>>[
      _loadEvents(showLoading: false),
      _loadQueues(showLoading: false),
    ]);
  }

  Future<void> _loadEvents({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _eventsLoading = true;
        _eventsError = null;
        _eventsForbidden = false;
      });
    }
    try {
      final data = await widget.api.events(limit: 100);
      if (!mounted) return;
      setState(() {
        _events = asJsonMapList(data['events']);
        _eventsNextBeforeId = asJsonInt(data['next_before_id']);
        _eventsLoading = false;
        _eventsError = null;
        _eventsForbidden = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _eventsLoading = false;
        _eventsForbidden = isAdminForbiddenError(error);
        _eventsError = describeAdminError(error);
      });
    }
  }

  Future<void> _loadMoreEvents() async {
    if (_loadingMoreEvents) return;
    final beforeId = _eventsNextBeforeId;
    if (beforeId == null || beforeId <= 0) return;
    setState(() => _loadingMoreEvents = true);
    try {
      final data = await widget.api.events(limit: 100, beforeId: beforeId);
      if (!mounted) return;
      final more = asJsonMapList(data['events']);
      setState(() {
        _events = <Map<String, dynamic>>[..._events, ...more];
        _eventsNextBeforeId = asJsonInt(data['next_before_id']);
        _loadingMoreEvents = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingMoreEvents = false);
      _showSnack(
        L10n.of(context).adminLoadMoreEventsFailed(describeAdminError(error)),
      );
    }
  }

  Future<void> _loadQueues({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _queuesLoading = true;
        _queuesError = null;
        _queuesForbidden = false;
      });
    }
    try {
      final data = await widget.api.queues();
      if (!mounted) return;
      setState(() {
        _queues = asJsonMapList(data['queues']);
        _failedJobs = asJsonMapList(data['failed_jobs']);
        _queuesLoading = false;
        _queuesError = null;
        _queuesForbidden = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _queuesLoading = false;
        _queuesForbidden = isAdminForbiddenError(error);
        _queuesError = describeAdminError(error);
      });
    }
  }

  Future<void> _retryJob(String riverJobId) async {
    if (riverJobId.isEmpty || _retryingJobs.contains(riverJobId)) return;
    setState(() => _retryingJobs.add(riverJobId));
    try {
      await widget.api.retryRiverJob(riverJobId);
      if (!mounted) return;
      setState(() => _retryingJobs.remove(riverJobId));
      _showSnack(L10n.of(context).adminJobRetrySubmitted);
      await _loadQueues(showLoading: false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _retryingJobs.remove(riverJobId));
      final l10n = L10n.of(context);
      final message = isAdminForbiddenError(error)
          ? l10n.adminForbiddenTitle
          : l10n.adminRetryFailed(describeAdminError(error));
      _showSnack(message);
    }
  }

  String _errorsText(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    if (raw is List) {
      return raw
          .map((item) => item.toString())
          .join(L10n.current.adminErrorSeparator);
    }
    return raw.toString();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: RefreshIndicator(
          onRefresh: _loadAll,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(tokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildEventsCard(tokens, l10n),
                SizedBox(height: tokens.space4),
                _buildQueuesCard(tokens, l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEventsCard(KimiTokens tokens, AppLocalizations l10n) {
    final nextBeforeId = _eventsNextBeforeId;
    final canLoadMore =
        !_loadingMoreEvents && nextBeforeId != null && nextBeforeId > 0;
    return AdminSectionCard(
      title: l10n.adminEventsTitle,
      icon: Icons.event_note_outlined,
      trailing: IconButton(
        key: const ValueKey('events-refresh-button'),
        tooltip: l10n.adminRefreshEvents,
        onPressed: _eventsLoading ? null : () => _loadEvents(),
        icon: const Icon(Icons.refresh, size: 20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_eventsLoading && _events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_eventsError != null && _events.isEmpty)
            AdminErrorCard(
              message: _eventsError!,
              forbidden: _eventsForbidden,
              onRetry: () => _loadEvents(),
            )
          else if (_events.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: tokens.space4),
              child: Text(
                l10n.adminNoEvents,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textTertiary,
                ),
              ),
            )
          else
            Column(
              children: [
                for (final event in _events)
                  _EventRow(event: event, tokens: tokens),
              ],
            ),
          SizedBox(height: tokens.space3),
          Center(
            child: OutlinedButton(
              key: const ValueKey('events-load-more-button'),
              onPressed: canLoadMore ? _loadMoreEvents : null,
              child: _loadingMoreEvents
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.adminLoadEarlier),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueuesCard(KimiTokens tokens, AppLocalizations l10n) {
    return AdminSectionCard(
      title: l10n.adminQueuesTitle,
      icon: Icons.queue_outlined,
      trailing: IconButton(
        key: const ValueKey('queues-refresh-button'),
        tooltip: l10n.adminRefreshQueues,
        onPressed: _queuesLoading ? null : () => _loadQueues(),
        icon: const Icon(Icons.refresh, size: 20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_queuesLoading && _queues.isEmpty && _failedJobs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_queuesError != null &&
              _queues.isEmpty &&
              _failedJobs.isEmpty)
            AdminErrorCard(
              message: _queuesError!,
              forbidden: _queuesForbidden,
              onRetry: () => _loadQueues(),
            )
          else ...[
            if (_queues.isEmpty)
              Text(
                l10n.adminNoQueues,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textTertiary,
                ),
              )
            else
              for (final queue in _queues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _QueueRow(queue: queue, tokens: tokens),
                ),
            SizedBox(height: tokens.space3),
            Text(
              l10n.adminFailedJobsTitle(_failedJobs.length),
              style: TextStyle(
                fontSize: tokens.fontBase,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            SizedBox(height: tokens.space2),
            if (_failedJobs.isEmpty)
              Text(
                l10n.adminNoFailedJobs,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  color: tokens.textTertiary,
                ),
              )
            else
              for (final job in _failedJobs)
                _FailedJobCard(
                  job: job,
                  tokens: tokens,
                  expanded: _expandedArgs.contains(
                    (job['river_job_id'] ?? '').toString(),
                  ),
                  retrying: _retryingJobs.contains(
                    (job['river_job_id'] ?? '').toString(),
                  ),
                  onToggleArgs: () {
                    final jobKey = (job['river_job_id'] ?? '').toString();
                    setState(() {
                      if (_expandedArgs.contains(jobKey)) {
                        _expandedArgs.remove(jobKey);
                      } else {
                        _expandedArgs.add(jobKey);
                      }
                    });
                  },
                  onRetry: () =>
                      _retryJob((job['river_job_id'] ?? '').toString()),
                  errorsText: _errorsText(job['errors']),
                ),
          ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.tokens});

  final Map<String, dynamic> event;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final type = event['type']?.toString() ?? 'event';
    final summary = event['summary']?.toString() ?? '';
    final atMs = asJsonInt(event['at_ms']);
    final sessionId = event['session_id']?.toString();
    final userId = event['user_id']?.toString();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(tokens.radiusSm),
                ),
                child: Text(
                  type,
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    fontWeight: FontWeight.w600,
                    color: tokens.brand,
                  ),
                ),
              ),
              Text(
                formatClockMs(atMs),
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.textTertiary,
                ),
              ),
              if (userId != null && userId.isNotEmpty)
                Text(
                  l10n.adminUserLabel(userId),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
              if (sessionId != null && sessionId.isNotEmpty)
                Text(
                  l10n.adminSessionLabel(sessionId),
                  style: TextStyle(
                    fontSize: tokens.fontXs,
                    color: tokens.textTertiary,
                  ),
                ),
            ],
          ),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              summary,
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.queue, required this.tokens});

  final Map<String, dynamic> queue;
  final KimiTokens tokens;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final name = queue['name']?.toString() ?? '--';
    return Container(
      padding: EdgeInsets.all(tokens.space3),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: tokens.fontBase,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          SizedBox(height: tokens.space2),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _CountChip(
                label: l10n.adminQueueAvailable,
                value: asJsonInt(queue['available']),
                tokens: tokens,
              ),
              _CountChip(
                label: l10n.settingsProcessStateRunning,
                value: asJsonInt(queue['running']),
                tokens: tokens,
              ),
              _CountChip(
                label: l10n.settingsJobStateRetryable,
                value: asJsonInt(queue['retryable']),
                tokens: tokens,
              ),
              _CountChip(
                label: l10n.settingsJobStateScheduled,
                value: asJsonInt(queue['scheduled']),
                tokens: tokens,
              ),
              _CountChip(
                label: l10n.settingsJobStateFailed,
                value: asJsonInt(queue['failed']),
                tokens: tokens,
                danger: (asJsonInt(queue['failed']) ?? 0) > 0,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.value,
    required this.tokens,
    this.danger = false,
  });

  final String label;
  final int? value;
  final KimiTokens tokens;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? tokens.danger : tokens.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: danger
            ? tokens.danger.withValues(alpha: 0.1)
            : tokens.bgElevated,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
        border: Border.all(
          color: danger
              ? tokens.danger.withValues(alpha: 0.35)
              : tokens.borderSubtle,
        ),
      ),
      child: Text(
        '$label ${value ?? '--'}',
        style: TextStyle(fontSize: tokens.fontXs, color: color),
      ),
    );
  }
}

class _FailedJobCard extends StatelessWidget {
  const _FailedJobCard({
    required this.job,
    required this.tokens,
    required this.expanded,
    required this.retrying,
    required this.onToggleArgs,
    required this.onRetry,
    required this.errorsText,
  });

  final Map<String, dynamic> job;
  final KimiTokens tokens;
  final bool expanded;
  final bool retrying;
  final VoidCallback onToggleArgs;
  final VoidCallback onRetry;
  final String errorsText;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final jobKey = (job['river_job_id'] ?? '').toString();
    final kind = job['kind']?.toString() ?? '--';
    final queue = job['queue']?.toString() ?? '--';
    final state = job['state']?.toString() ?? '--';
    final attempt = asJsonInt(job['attempt']);
    final maxAttempts = asJsonInt(job['max_attempts']);
    final argsPreview = job['args_preview']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.all(tokens.space3),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind,
                      style: TextStyle(
                        fontSize: tokens.fontBase,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    SizedBox(height: tokens.space1),
                    Text(
                      l10n.adminJobMeta(
                        '${attempt ?? '--'}',
                        jobKey,
                        '${maxAttempts ?? '--'}',
                        queue,
                        jobStateLabel(state, l10n: l10n),
                      ),
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: ValueKey('retry-job-$jobKey'),
                onPressed: retrying ? null : onRetry,
                child: retrying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.commonRetry),
              ),
            ],
          ),
          if (errorsText.isNotEmpty) ...[
            SizedBox(height: tokens.space2),
            Text(
              l10n.adminJobErrors(errorsText),
              style: TextStyle(fontSize: tokens.fontXs, color: tokens.danger),
            ),
          ],
          if (argsPreview.isNotEmpty) ...[
            SizedBox(height: tokens.space1),
            TextButton(
              key: ValueKey('toggle-args-$jobKey'),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onToggleArgs,
              child: Text(expanded ? l10n.adminHideArgs : l10n.adminShowArgs),
            ),
            if (expanded)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(tokens.space2),
                decoration: BoxDecoration(
                  color: tokens.codeBg,
                  borderRadius: BorderRadius.circular(tokens.radiusSm),
                ),
                child: SelectableText(
                  argsPreview,
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kimiMonoFontFallback,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
