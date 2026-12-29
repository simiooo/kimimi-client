import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/kimi_theme.dart';
import '../data/admin_gateway_api.dart';
import '../domain/settings_formatters.dart';
import 'admin_widgets.dart';

/// 会话与诊断工具 Tab：强制重订阅、诊断 ZIP 包导出/下载/分享、
/// 按需实时诊断流开关。
class AdminDiagnosticsTab extends StatefulWidget {
  const AdminDiagnosticsTab({
    super.key,
    required this.api,
    this.autoLoad = true,
    this.refreshToken = 0,
    this.sessionCandidates = const <String>[],
    this.saveBytesCallback,
    this.onToggleLiveDiag,
  });

  final AdminGatewayApi api;
  final bool autoLoad;
  final int refreshToken;
  final List<String> sessionCandidates;
  final SaveDiagnosticBytesCallback? saveBytesCallback;
  final ValueChanged<bool>? onToggleLiveDiag;

  @override
  State<AdminDiagnosticsTab> createState() => _AdminDiagnosticsTabState();
}

class _AdminDiagnosticsTabState extends State<AdminDiagnosticsTab> {
  final TextEditingController _sessionController = TextEditingController();
  bool _resubscribing = false;
  String? _resubscribeMessage;
  bool _resubscribeIsError = false;

  bool _exporting = false;
  Map<String, dynamic>? _exportData;
  String? _exportError;
  bool _exportRateLimited = false;
  bool _downloading = false;
  String? _downloadMessage;
  bool _downloadIsError = false;

  bool _liveDiag = false;

  @override
  void dispose() {
    _sessionController.dispose();
    super.dispose();
  }

  Future<void> _resubscribe() async {
    if (_resubscribing) return;
    final sessionId = _sessionController.text.trim();
    if (sessionId.isEmpty) {
      setState(() {
        _resubscribeMessage = '请输入会话 ID';
        _resubscribeIsError = true;
      });
      return;
    }
    setState(() {
      _resubscribing = true;
      _resubscribeMessage = null;
      _resubscribeIsError = false;
    });
    try {
      final data = await widget.api.resubscribeSession(sessionId);
      if (!mounted) return;
      final ok = data['resubscribed'];
      setState(() {
        _resubscribing = false;
        _resubscribeIsError = ok == false;
        _resubscribeMessage = ok == false
            ? '会话 $sessionId 未能重订阅'
            : '已触发会话 $sessionId 强制重订阅';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _resubscribing = false;
        _resubscribeIsError = true;
        _resubscribeMessage = isAdminForbiddenError(error)
            ? '需要系统管理员权限（403）'
            : '重订阅失败：${describeAdminError(error)}';
      });
    }
  }

  Future<void> _exportDiagnostics() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _exportError = null;
      _exportRateLimited = false;
      _exportData = null;
      _downloadMessage = null;
      _downloadIsError = false;
    });
    try {
      final data = await widget.api.diagnosticsExport();
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportData = data;
      });
    } catch (error) {
      if (!mounted) return;
      final rateLimited = isRateLimitedError(error);
      setState(() {
        _exporting = false;
        _exportRateLimited = rateLimited;
        _exportError = rateLimited
            ? '诊断导出过于频繁，请 5 分钟后再试'
            : (isAdminForbiddenError(error)
                  ? '需要系统管理员权限（403）'
                  : '导出失败：${describeAdminError(error)}');
      });
    }
  }

  Future<void> _defaultShareBytes(String fileName, List<int> bytes) async {
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(
            Uint8List.fromList(bytes),
            name: fileName,
            mimeType: 'application/zip',
          ),
        ],
        fileNameOverrides: <String>[fileName],
      ),
    );
  }

  Future<void> _downloadExport() async {
    if (_downloading) return;
    final exportData = _exportData;
    if (exportData == null) return;
    final id = (exportData['id'] ?? 'unknown').toString();
    final downloadUrl =
        (exportData['download_url'] ?? '/api/v1/admin/diagnostics/$id/download')
            .toString();
    setState(() {
      _downloading = true;
      _downloadMessage = null;
      _downloadIsError = false;
    });
    try {
      final bytes = await widget.api.downloadDiagnostics(downloadUrl);
      if (!mounted) return;
      final fileName = 'kimimi-diagnostics-$id.zip';
      final saver = widget.saveBytesCallback ?? _defaultShareBytes;
      await saver(fileName, bytes);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadIsError = false;
        _downloadMessage = '已生成诊断包（${formatBytes(bytes.length)}）：$fileName';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadIsError = true;
        _downloadMessage = '下载诊断包失败：${describeAdminError(error)}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return AdminTabScrollBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildResubscribeCard(tokens),
          SizedBox(height: tokens.space4),
          _buildExportCard(tokens),
          SizedBox(height: tokens.space4),
          _buildLiveDiagCard(tokens),
        ],
      ),
    );
  }

  Widget _buildResubscribeCard(KimiTokens tokens) {
    final current = _sessionController.text.trim();
    return AdminSectionCard(
      title: '强制重订阅会话',
      icon: Icons.sync_alt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '向 Gateway 发送 :resubscribe，强制重订阅该会话并重发快照，'
            '用于单个会话卡顿时原地恢复。',
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          if (widget.sessionCandidates.isNotEmpty) ...[
            SizedBox(height: tokens.space3),
            Text(
              '候选会话',
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: tokens.textSecondary,
              ),
            ),
            SizedBox(height: tokens.space1),
            Wrap(
              spacing: tokens.space2,
              runSpacing: tokens.space1,
              children: [
                for (final candidate in widget.sessionCandidates)
                  ChoiceChip(
                    key: ValueKey('resubscribe-candidate-$candidate'),
                    label: Text(candidate),
                    selected: current == candidate,
                    onSelected: _resubscribing
                        ? null
                        : (_) {
                            _sessionController.text = candidate;
                            setState(() {});
                          },
                  ),
              ],
            ),
          ],
          SizedBox(height: tokens.space3),
          TextField(
            key: const ValueKey('resubscribe-session-field'),
            controller: _sessionController,
            enabled: !_resubscribing,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '会话 ID（session_id）',
              hintText: '输入要重订阅的 session_id',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          SizedBox(height: tokens.space3),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('resubscribe-button'),
              onPressed: (_resubscribing || current.isEmpty)
                  ? null
                  : _resubscribe,
              icon: _resubscribing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: Text(_resubscribing ? '重订阅中…' : '强制重订阅'),
            ),
          ),
          if (_resubscribeMessage != null) ...[
            SizedBox(height: tokens.space2),
            Text(
              _resubscribeMessage!,
              key: const ValueKey('resubscribe-result-text'),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: _resubscribeIsError ? tokens.danger : tokens.success,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExportCard(KimiTokens tokens) {
    final exportData = _exportData;
    final expiresAtMs = exportData == null
        ? null
        : asJsonInt(exportData['expires_at_ms']);
    final id = exportData?['id']?.toString();
    final downloadUrl = exportData?['download_url']?.toString();
    return AdminSectionCard(
      title: '导出诊断 ZIP 包',
      icon: Icons.folder_zip_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '生成脱敏诊断包（summary / 配置脱敏 / 进程状态 / 指标 / 连接台账 / '
            '治理事件 / 日志 tail 等），有效期 10 分钟；5 分钟内最多导出 2 次。',
            style: TextStyle(
              fontSize: tokens.fontSm,
              color: tokens.textSecondary,
            ),
          ),
          SizedBox(height: tokens.space3),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('diagnostics-export-button'),
              onPressed: _exporting ? null : _exportDiagnostics,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.description_outlined),
              label: Text(_exporting ? '正在生成诊断包…' : '导出诊断 ZIP 包'),
            ),
          ),
          if (_exportError != null) ...[
            SizedBox(height: tokens.space2),
            Text(
              _exportError!,
              key: const ValueKey('diagnostics-export-error'),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: _exportRateLimited ? tokens.warning : tokens.danger,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (exportData != null) ...[
            SizedBox(height: tokens.space3),
            Container(
              width: double.infinity,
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
                    expiresAtMs == null
                        ? '诊断包已生成'
                        : '诊断包已生成，有效期至 '
                              '${formatClockMs(expiresAtMs, includeSeconds: false)}',
                    key: const ValueKey('diagnostics-export-status'),
                    style: TextStyle(
                      fontSize: tokens.fontSm,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                  if (id != null && id.isNotEmpty) ...[
                    SizedBox(height: tokens.space1),
                    Text(
                      '诊断包 ID：$id',
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                  if (downloadUrl != null && downloadUrl.isNotEmpty) ...[
                    SizedBox(height: tokens.space1),
                    SelectableText(
                      downloadUrl,
                      style: TextStyle(
                        fontSize: tokens.fontXs,
                        color: tokens.textTertiary,
                      ),
                    ),
                  ],
                  SizedBox(height: tokens.space3),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const ValueKey('diagnostics-download-button'),
                      onPressed: _downloading ? null : _downloadExport,
                      icon: _downloading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_outlined),
                      label: Text(_downloading ? '正在下载…' : '下载并保存/分享'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_downloadMessage != null) ...[
            SizedBox(height: tokens.space2),
            Text(
              _downloadMessage!,
              key: const ValueKey('diagnostics-download-message'),
              style: TextStyle(
                fontSize: tokens.fontSm,
                color: _downloadIsError ? tokens.danger : tokens.success,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveDiagCard(KimiTokens tokens) {
    return Material(
      color: tokens.bgElevated,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusLg),
        side: BorderSide(color: tokens.borderSubtle),
      ),
      child: SwitchListTile(
        key: const ValueKey('live-diag-switch'),
        value: _liveDiag,
        onChanged: (value) {
          setState(() => _liveDiag = value);
          widget.onToggleLiveDiag?.call(value);
        },
        title: const Text('按需实时诊断流'),
        subtitle: Text(
          _liveDiag ? '实时诊断流已开启（每秒/每周期上报网关指标）' : '开启后仅在当前页面订阅实时网关指标，关闭或离开页面即停止',
          style: TextStyle(
            fontSize: tokens.fontXs,
            color: tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}
