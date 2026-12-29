import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../data/host_service.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_import_parser.dart';
import '../domain/host_models.dart';
import '../state/hosts_providers.dart';
import 'host_qr_scanner_page.dart';

/// 新增 / 编辑主机全屏页面。
///
/// [hostId] 为 null 表示新增；传入已有 `hostId` 表示编辑（保留原 host_id 与
/// 凭据关联）。`onSaved` 为空时保存成功后尝试 pop 返回新档案。
class AddOrEditHostPage extends StatelessWidget {
  const AddOrEditHostPage({
    super.key,
    this.hostId,
    this.initialImportText,
    this.onSaved,
    this.onInviteLink,
    this.readClipboard,
    this.scanQrCode,
    this.service,
  });

  final String? hostId;
  final String? initialImportText;
  final ValueChanged<AppHostProfile>? onSaved;

  /// 解析到 `kimiapp://invite` 时的上层回调（跳转邀请注册页）。
  final void Function(String baseUrl, String code)? onInviteLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? scanQrCode;

  /// 测试可注入自定义 HostService；生产走 Riverpod provider。
  final HostService? service;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(hostId == null ? '添加主机' : '编辑主机')),
      body: SafeArea(
        child: _HostForm(
          hostId: hostId,
          initialImportText: initialImportText,
          onSaved: onSaved,
          onInviteLink: onInviteLink,
          readClipboard: readClipboard,
          scanQrCode: scanQrCode,
          service: service,
        ),
      ),
    );
  }
}

/// 底部弹层形态的添加主机表单。
class AddHostSheet extends StatelessWidget {
  const AddHostSheet({
    super.key,
    this.initialImportText,
    this.onSaved,
    this.onInviteLink,
    this.readClipboard,
    this.scanQrCode,
    this.service,
  });

  final String? initialImportText;
  final ValueChanged<AppHostProfile>? onSaved;
  final void Function(String baseUrl, String code)? onInviteLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? scanQrCode;
  final HostService? service;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: tokens.bgElevated,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            top: tokens.space4,
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.82,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: tokens.space4),
                  child: Text(
                    '添加主机',
                    style: TextStyle(
                      fontSize: tokens.fontLg,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                SizedBox(height: tokens.space2),
                Expanded(
                  child: _HostForm(
                    initialImportText: initialImportText,
                    onSaved: onSaved,
                    onInviteLink: onInviteLink,
                    readClipboard: readClipboard,
                    scanQrCode: scanQrCode,
                    service: service,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 打开添加主机 BottomSheet；返回保存成功的主机档案（取消返回 null）。
Future<AppHostProfile?> showAddHostSheet(
  BuildContext context, {
  String? initialImportText,
  void Function(String baseUrl, String code)? onInviteLink,
  HostService? service,
}) {
  return showModalBottomSheet<AppHostProfile>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AddHostSheet(
      initialImportText: initialImportText,
      onInviteLink: onInviteLink,
      service: service,
      onSaved: (host) => Navigator.of(sheetContext).pop(host),
    ),
  );
}

class _HostForm extends ConsumerStatefulWidget {
  const _HostForm({
    this.hostId,
    this.initialImportText,
    this.onSaved,
    this.onInviteLink,
    this.readClipboard,
    this.scanQrCode,
    this.service,
  });

  final String? hostId;
  final String? initialImportText;
  final ValueChanged<AppHostProfile>? onSaved;
  final void Function(String baseUrl, String code)? onInviteLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? scanQrCode;
  final HostService? service;

  @override
  ConsumerState<_HostForm> createState() => _HostFormState();
}

class _HostFormState extends ConsumerState<_HostForm> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _lanController = TextEditingController();
  final TextEditingController _publicController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _importController = TextEditingController();

  HostMode _mode = HostMode.gateway;
  bool _obscureToken = true;
  bool _saving = false;
  bool _testing = false;
  bool _scanning = false;
  bool _loadingExisting = false;
  AppHostProfile? _existing;
  String? _errorMessage;
  String? _importNotice;
  HostConnectionTestResult? _probeResult;

  HostService get _service => widget.service ?? ref.read(hostServiceProvider);

  @override
  void initState() {
    super.initState();
    if (widget.hostId != null) {
      _loadingExisting = true;
      Future<void>.microtask(_loadExisting);
    }
    final importText = widget.initialImportText;
    if (importText != null && importText.trim().isNotEmpty) {
      Future<void>.microtask(() {
        if (!mounted) return;
        _applyImportText(importText);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _lanController.dispose();
    _publicController.dispose();
    _tokenController.dispose();
    _importController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    final hostId = widget.hostId;
    if (hostId == null) return;
    try {
      final existing = await _service.getHost(hostId);
      if (!mounted) return;
      setState(() {
        _loadingExisting = false;
        _existing = existing;
        if (existing != null) {
          _nameController.text = existing.name;
          _mode = existing.mode;
          _lanController.text = existing.lanBaseUrl ?? '';
          _publicController.text = existing.publicBaseUrl ?? '';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingExisting = false;
        _errorMessage = '加载主机信息失败，请稍后重试';
      });
    }
  }

  Future<String?> _readClipboardDefault() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  void _applyImportText(String raw) {
    try {
      final result = parseHostImportText(raw);
      if (result.isInvite) {
        final url = result.inviteUrl ?? '';
        final code = result.inviteCode ?? '';
        if (widget.onInviteLink != null) {
          setState(() {
            _errorMessage = null;
            _importNotice = '已识别邀请链接，正在前往邀请码注册';
          });
          widget.onInviteLink!(url, code);
        } else {
          setState(() {
            _errorMessage = null;
            _importNotice = '已识别邀请链接（邀请码：$code），请使用「邀请码注册」';
          });
        }
        return;
      }
      setState(() {
        _errorMessage = null;
        final baseUrl = result.baseUrl;
        if (baseUrl != null) {
          _lanController.text = baseUrl;
        }
        final token = result.token;
        if (token != null && token.isNotEmpty) {
          _tokenController.text = token;
          _mode = HostMode.direct;
        }
        final name = result.name;
        if (name != null &&
            name.isNotEmpty &&
            _nameController.text.trim().isEmpty) {
          _nameController.text = name;
        }
        _importNotice = token != null
            ? '已导入地址与访问令牌（令牌已隐藏）'
            : '已导入地址：${result.displayText}';
      });
    } on FormatException catch (error) {
      setState(() {
        _errorMessage = error.message;
        _importNotice = null;
      });
    }
  }

  void _parseImportField() {
    final raw = _importController.text;
    if (raw.trim().isEmpty) {
      setState(() => _errorMessage = '请先粘贴链接或配对字符串');
      return;
    }
    _applyImportText(raw);
  }

  Future<void> _importFromClipboard() async {
    final reader = widget.readClipboard ?? _readClipboardDefault;
    String? text;
    try {
      text = await reader();
    } catch (_) {
      text = null;
    }
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      setState(() => _errorMessage = '剪贴板中没有可导入的文本');
      return;
    }
    _importController.text = text;
    _applyImportText(text);
  }

  Future<void> _scanQr() async {
    if (_scanning) return;
    _scanning = true;
    try {
      final String? raw;
      if (widget.scanQrCode != null) {
        raw = await widget.scanQrCode!(context);
      } else {
        raw = await Navigator.of(context).push<String>(
          MaterialPageRoute<String>(builder: (_) => const HostQrScannerPage()),
        );
      }
      if (!mounted) return;
      if (raw == null || raw.trim().isEmpty) {
        setState(() {
          _errorMessage = null;
          _importNotice = '未能扫码或未获得相机权限，已切换为手动粘贴 / 输入';
        });
        return;
      }
      _importController.text = raw;
      _applyImportText(raw);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importNotice = '无法打开相机，请改用「从粘贴链接导入」或手动输入';
      });
    } finally {
      _scanning = false;
    }
  }

  Future<void> _testConnection() async {
    if (_testing) return;
    _testing = true;
    if (mounted) {
      setState(() {
        _testing = true;
        _errorMessage = null;
        _probeResult = null;
      });
    }
    try {
      final result = await _service.testConnection(
        mode: _mode,
        lanBaseUrl: _lanController.text,
        publicBaseUrl: _publicController.text,
        bearerToken: _mode == HostMode.direct ? _tokenController.text : null,
      );
      if (!mounted) return;
      setState(() {
        _probeResult = result;
        _errorMessage = result.mismatch ? result.message : null;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = '测试连接失败，请检查网络与地址');
    } finally {
      _testing = false;
      if (mounted) {
        setState(() {
          _testing = false;
        });
      }
    }
  }

  Future<void> _save() async {
    // 同步闩锁：必须在第一个 await 之前设置，防止连点重复保存。
    if (_saving) return;
    _saving = true;
    if (mounted) {
      setState(() {
        _saving = true;
        _errorMessage = null;
        _importNotice = null;
      });
    }
    try {
      final lanText = _lanController.text.trim();
      final pubText = _publicController.text.trim();
      if (lanText.isEmpty && pubText.isEmpty) {
        throw const FormatException('请至少填写一个服务器地址');
      }
      final tokenText = _tokenController.text.trim();
      if (_mode == HostMode.direct && tokenText.isEmpty && _existing == null) {
        throw const FormatException('请输入直连访问令牌');
      }

      final AppHostProfile saved;
      if (widget.service != null) {
        saved = await widget.service!.saveHost(
          hostId: widget.hostId,
          name: _nameController.text,
          mode: _mode,
          lanBaseUrl: lanText.isEmpty ? null : lanText,
          publicBaseUrl: pubText.isEmpty ? null : pubText,
          bearerToken: _mode == HostMode.direct && tokenText.isNotEmpty
              ? tokenText
              : null,
        );
      } else {
        saved = await ref
            .read(hostsNotifierProvider.notifier)
            .saveHost(
              hostId: widget.hostId,
              name: _nameController.text,
              mode: _mode,
              lanBaseUrl: lanText.isEmpty ? null : lanText,
              publicBaseUrl: pubText.isEmpty ? null : pubText,
              bearerToken: _mode == HostMode.direct && tokenText.isNotEmpty
                  ? tokenText
                  : null,
            );
      }
      if (!mounted) return;
      // 保存成功后清掉内存输入框中的明文令牌。
      _tokenController.clear();
      final callback = widget.onSaved;
      if (callback != null) {
        callback(saved);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(saved);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } on DualAddressMismatchException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = '保存失败，请检查地址与网络后重试');
      }
    } finally {
      _saving = false;
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth >= 840 ? 640.0 : 560.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            tokens.space4,
            tokens.space4,
            tokens.space4,
            tokens.space6,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: _loadingExisting
                  ? Padding(
                      key: const ValueKey('edit-host-loading'),
                      padding: EdgeInsets.symmetric(vertical: tokens.space8),
                      child: const Center(child: CircularProgressIndicator()),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label(tokens, '快速导入'),
                        SizedBox(height: tokens.space2),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey('host-import-text-field'),
                                controller: _importController,
                                minLines: 1,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  hintText: '粘贴配对链接或 kimiapp://invite 链接',
                                ),
                              ),
                            ),
                            SizedBox(width: tokens.space2),
                            OutlinedButton(
                              key: const ValueKey('host-parse-import-button'),
                              onPressed: _parseImportField,
                              child: const Text('解析'),
                            ),
                          ],
                        ),
                        SizedBox(height: tokens.space2),
                        Wrap(
                          spacing: tokens.space2,
                          runSpacing: tokens.space2,
                          children: [
                            OutlinedButton.icon(
                              key: const ValueKey(
                                'host-import-clipboard-button',
                              ),
                              onPressed: _importFromClipboard,
                              icon: const Icon(KimiIcons.clipboard, size: 18),
                              label: const Text('从粘贴链接导入'),
                            ),
                            OutlinedButton.icon(
                              key: const ValueKey('host-scan-qr-button'),
                              onPressed: _scanQr,
                              icon: const Icon(KimiIcons.scanLine, size: 18),
                              label: const Text('扫码添加'),
                            ),
                          ],
                        ),
                        if (_importNotice != null) ...[
                          SizedBox(height: tokens.space2),
                          Text(
                            _importNotice!,
                            key: const ValueKey('host-import-notice-text'),
                            style: TextStyle(
                              color: tokens.textSecondary,
                              fontSize: tokens.fontSm,
                            ),
                          ),
                        ],
                        SizedBox(height: tokens.space4),
                        _label(tokens, '主机名称（可选）'),
                        SizedBox(height: tokens.space2),
                        TextField(
                          key: const ValueKey('host-name-field'),
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: '例如：家里电脑、公司工作站',
                          ),
                        ),
                        SizedBox(height: tokens.space4),
                        _label(tokens, '接入模式'),
                        SizedBox(height: tokens.space2),
                        _ModeSelector(
                          mode: _mode,
                          onChanged: (mode) => setState(() => _mode = mode),
                        ),
                        SizedBox(height: tokens.space2),
                        Text(
                          _mode == HostMode.gateway
                              ? '通过协同网关连接，支持多用户与跨设备草稿同步'
                              : '直连 kimi web（kap-server），仅本机保存草稿且无多人协同',
                          style: TextStyle(
                            color: tokens.textTertiary,
                            fontSize: tokens.fontXs,
                          ),
                        ),
                        SizedBox(height: tokens.space4),
                        _label(tokens, '局域网地址'),
                        SizedBox(height: tokens.space2),
                        TextField(
                          key: const ValueKey('host-lan-url-field'),
                          controller: _lanController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            hintText: 'http://192.168.31.47:18800',
                          ),
                        ),
                        SizedBox(height: tokens.space4),
                        _label(tokens, '公网地址（可选）'),
                        SizedBox(height: tokens.space2),
                        TextField(
                          key: const ValueKey('host-public-url-field'),
                          controller: _publicController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            hintText: 'https://home.example.com',
                          ),
                        ),
                        if (_mode == HostMode.direct) ...[
                          SizedBox(height: tokens.space4),
                          _label(tokens, '直连访问令牌'),
                          SizedBox(height: tokens.space2),
                          TextField(
                            key: const ValueKey('host-token-field'),
                            controller: _tokenController,
                            obscureText: _obscureToken,
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: InputDecoration(
                              hintText: _existing != null
                                  ? '已保存访问令牌，留空表示保留原令牌'
                                  : '粘贴 http://host:58627/#token=... 中的令牌',
                              suffixIcon: IconButton(
                                key: const ValueKey(
                                  'host-token-visibility-toggle',
                                ),
                                tooltip: _obscureToken ? '显示令牌' : '隐藏令牌',
                                onPressed: () => setState(
                                  () => _obscureToken = !_obscureToken,
                                ),
                                icon: Icon(
                                  _obscureToken
                                      ? KimiIcons.eye
                                      : KimiIcons.eyeOff,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                        SizedBox(height: tokens.space4),
                        if (_probeResult != null) ...[
                          Container(
                            padding: EdgeInsets.all(tokens.space3),
                            decoration: BoxDecoration(
                              color: _probeResult!.ok
                                  ? tokens.success.withValues(alpha: 0.08)
                                  : tokens.danger.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(
                                tokens.radiusMd,
                              ),
                              border: Border.all(
                                color: _probeResult!.ok
                                    ? tokens.success.withValues(alpha: 0.3)
                                    : tokens.danger.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _probeResult!.ok
                                      ? KimiIcons.checkCircle
                                      : KimiIcons.alertCircle,
                                  size: 18,
                                  color: _probeResult!.ok
                                      ? tokens.success
                                      : tokens.danger,
                                ),
                                SizedBox(width: tokens.space2),
                                Expanded(
                                  child: Text(
                                    _probeResult!.message ?? '',
                                    key: const ValueKey(
                                      'host-probe-result-text',
                                    ),
                                    style: TextStyle(
                                      color: _probeResult!.ok
                                          ? tokens.success
                                          : tokens.danger,
                                      fontSize: tokens.fontSm,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: tokens.space3),
                        ],
                        if (_errorMessage != null) ...[
                          Text(
                            _errorMessage!,
                            key: const ValueKey('host-form-error-text'),
                            style: TextStyle(
                              color: tokens.danger,
                              fontSize: tokens.fontSm,
                            ),
                          ),
                          SizedBox(height: tokens.space3),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const ValueKey('host-test-button'),
                                onPressed: _testing ? null : _testConnection,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_testing)
                                      SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: tokens.textSecondary,
                                        ),
                                      )
                                    else
                                      Icon(
                                        KimiIcons.wifi,
                                        size: 18,
                                        color: tokens.textSecondary,
                                      ),
                                    SizedBox(width: tokens.space2),
                                    const Text('测试连接'),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: tokens.space3),
                            Expanded(
                              child: FilledButton(
                                key: const ValueKey('save-host-button'),
                                onPressed: _saving ? null : _save,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_saving)
                                      const SizedBox(
                                        key: ValueKey('save-host-progress'),
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    else
                                      const Icon(KimiIcons.check, size: 18),
                                    SizedBox(width: tokens.space2),
                                    Text(_saving ? '保存中…' : '保存'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: tokens.space4),
                        Container(
                          padding: EdgeInsets.all(tokens.space3),
                          decoration: BoxDecoration(
                            color: tokens.bgSurface,
                            borderRadius: BorderRadius.circular(
                              tokens.radiusMd,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                KimiIcons.shieldCheck,
                                size: 16,
                                color: tokens.textTertiary,
                              ),
                              SizedBox(width: tokens.space2),
                              Expanded(
                                child: Text(
                                  '凭据只保存在系统安全存储中；同时填写两个地址时会校验它们指向同一网关实例。',
                                  style: TextStyle(
                                    color: tokens.textTertiary,
                                    fontSize: tokens.fontXs,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _label(KimiTokens tokens, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: tokens.fontSm,
        fontWeight: FontWeight.w600,
        color: tokens.textSecondary,
      ),
    );
  }
}

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.mode, required this.onChanged});

  final HostMode mode;
  final ValueChanged<HostMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Container(
      padding: EdgeInsets.all(tokens.space1),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              key: const ValueKey('host-mode-gateway'),
              child: _ModeChip(
                label: '网关协同',
                icon: KimiIcons.globe,
                selected: mode == HostMode.gateway,
                onTap: () => onChanged(HostMode.gateway),
              ),
            ),
          ),
          SizedBox(width: tokens.space1),
          Expanded(
            child: SizedBox(
              key: const ValueKey('host-mode-direct'),
              child: _ModeChip(
                label: '直连 CLI',
                icon: KimiIcons.server,
                selected: mode == HostMode.direct,
                onTap: () => onChanged(HostMode.direct),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: selected ? tokens.bgElevated : Colors.transparent,
      borderRadius: BorderRadius.circular(tokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        onTap: onTap,
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            border: Border.all(
              color: selected ? tokens.brand : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? tokens.brand : tokens.textSecondary,
              ),
              SizedBox(width: tokens.space1 + 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? tokens.brand : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
