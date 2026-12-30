import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../data/host_service.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_import_parser.dart';
import '../domain/address_autofill.dart';
import '../domain/host_models.dart';
import '../state/hosts_providers.dart';
import 'host_copy.dart';
import 'gateway_address_field.dart';
import 'host_qr_scanner_page.dart';

/// 新增 / 编辑电脑全屏页面。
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
    this.addressProbe,
    this.service,
  });

  final String? hostId;
  final String? initialImportText;
  final ValueChanged<AppHostProfile>? onSaved;

  /// 解析到 `kimiapp://invite` 时的上层回调（跳转邀请注册页）。
  final void Function(String baseUrl, String code)? onInviteLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? scanQrCode;

  /// 地址输入防抖校验（为空时不发起网络探测）。
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;

  /// 测试可注入自定义 HostService；生产走 Riverpod provider。
  final HostService? service;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(hostId == null ? '添加电脑' : '编辑电脑')),
      body: SafeArea(
        child: _HostForm(
          hostId: hostId,
          initialImportText: initialImportText,
          onSaved: onSaved,
          onInviteLink: onInviteLink,
          readClipboard: readClipboard,
          scanQrCode: scanQrCode,
          addressProbe: addressProbe,
          service: service,
        ),
      ),
    );
  }
}

/// 底部弹层形态的添加电脑表单。
class AddHostSheet extends StatelessWidget {
  const AddHostSheet({
    super.key,
    this.initialImportText,
    this.onSaved,
    this.onInviteLink,
    this.readClipboard,
    this.scanQrCode,
    this.addressProbe,
    this.service,
  });

  final String? initialImportText;
  final ValueChanged<AppHostProfile>? onSaved;
  final void Function(String baseUrl, String code)? onInviteLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? scanQrCode;
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;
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
                    '添加电脑',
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
                    addressProbe: addressProbe,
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

/// 打开添加电脑 BottomSheet；返回保存成功的主机档案（取消返回 null）。
Future<AppHostProfile?> showAddHostSheet(
  BuildContext context, {
  String? initialImportText,
  void Function(String baseUrl, String code)? onInviteLink,
  Future<bool> Function(String normalizedBaseUrl)? addressProbe,
  HostService? service,
}) {
  return showModalBottomSheet<AppHostProfile>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AddHostSheet(
      initialImportText: initialImportText,
      onInviteLink: onInviteLink,
      addressProbe: addressProbe,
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
    this.addressProbe,
    this.service,
  });

  final String? hostId;
  final String? initialImportText;
  final ValueChanged<AppHostProfile>? onSaved;
  final void Function(String baseUrl, String code)? onInviteLink;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? scanQrCode;
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;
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
  bool _moreExpanded = false;
  bool _importExpanded = false;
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
          if ((existing.publicBaseUrl ?? '').trim().isNotEmpty ||
              existing.mode == HostMode.direct) {
            _moreExpanded = true;
          }
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingExisting = false;
        _errorMessage = '加载设备信息失败，请稍后重试';
      });
    }
  }

  Future<String?> _readClipboardDefault() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  String _humanizeImportText(String raw) {
    return raw
        .replaceAll('主机地址', '连接地址')
        .replaceAll('主机', '电脑')
        .replaceAll('url', '地址')
        .replaceAll('URL', '地址')
        .replaceAll('令牌', '密钥')
        .replaceAll('网关', '电脑');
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
            _importNotice = '已识别邀请链接（邀请码：$code）';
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
          _moreExpanded = true;
        }
        final name = result.name;
        if (name != null &&
            name.isNotEmpty &&
            _nameController.text.trim().isEmpty) {
          _nameController.text = name;
        }
        _importNotice = '已填入连接信息';
      });
    } on FormatException catch (error) {
      setState(() {
        _errorMessage = _humanizeImportText(error.message);
        _importNotice = null;
      });
    }
  }

  void _parseImportField() {
    final raw = _importController.text;
    if (raw.trim().isEmpty) {
      setState(() => _errorMessage = '请先粘贴连接文本');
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
      setState(() => _errorMessage = '剪贴板里没有可导入的内容');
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
          _importNotice = '未能扫码，已切换为手动输入';
        });
        return;
      }
      _importController.text = raw;
      _applyImportText(raw);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importNotice = '无法打开相机，请改用「粘贴导入」或手动输入';
      });
    } finally {
      _scanning = false;
    }
  }

  String _normalizeField(String raw) {
    if (raw.trim().isEmpty) return '';
    return normalizeGatewayAddressInput(raw);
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
        lanBaseUrl: _normalizeField(_lanController.text),
        publicBaseUrl: _normalizeField(_publicController.text),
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
      setState(() => _errorMessage = '检查连接失败，请检查网络与地址');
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
      final lanText = _normalizeField(_lanController.text);
      final pubText = _normalizeField(_publicController.text);
      if (lanText.isEmpty && pubText.isEmpty) {
        throw const FormatException('请填写连接地址');
      }
      final tokenText = _tokenController.text.trim();
      if (_mode == HostMode.direct && tokenText.isEmpty && _existing == null) {
        throw const FormatException('请输入连接密钥');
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
      // 保存成功后清掉内存输入框中的明文密钥。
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

  String _probeDisplayText(HostConnectionTestResult result) {
    if (result.ok) {
      final latency = result.latencyMs ?? result.preferredProbe?.latencyMs ?? 0;
      return '连接正常 · 延迟 $latency ms';
    }
    return friendlyHostError(result.message, fallback: '无法连接，请检查地址与网络');
  }

  void _setMode(HostMode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      if (mode == HostMode.direct) _moreExpanded = true;
    });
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
                        _QuickImportRow(
                          scanning: _scanning,
                          onScan: _scanQr,
                          onPaste: _importFromClipboard,
                          onTextImport: () => setState(() {
                            final next = !(_moreExpanded && _importExpanded);
                            _moreExpanded = next;
                            _importExpanded = next;
                          }),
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
                        _label(tokens, '设备名称（可选）'),
                        SizedBox(height: tokens.space2),
                        TextField(
                          key: const ValueKey('host-name-field'),
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: '例如：我的电脑',
                          ),
                        ),
                        SizedBox(height: tokens.space4),
                        _label(tokens, '连接方式'),
                        SizedBox(height: tokens.space2),
                        _ModeSelector(mode: _mode, onChanged: _setMode),
                        SizedBox(height: tokens.space4),
                        _label(tokens, '连接地址'),
                        SizedBox(height: tokens.space2),
                        GatewayAddressField(
                          fieldKey: const ValueKey('host-lan-url-field'),
                          controller: _lanController,
                          addressProbe: widget.addressProbe,
                          previewKey: const ValueKey('host-lan-url-preview'),
                          statusKey: const ValueKey(
                            'host-lan-url-probe-status',
                          ),
                          decoration: const InputDecoration(
                            hintText: '例如 192.168.1.8:18800',
                          ),
                        ),
                        SizedBox(height: tokens.space3),
                        _MoreOptionsToggle(
                          expanded: _moreExpanded,
                          onTap: () =>
                              setState(() => _moreExpanded = !_moreExpanded),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _moreExpanded
                              ? Padding(
                                  padding: EdgeInsets.only(top: tokens.space3),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      AnimatedSize(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        alignment: Alignment.topCenter,
                                        child: _importExpanded
                                            ? Padding(
                                                padding: EdgeInsets.only(
                                                  bottom: tokens.space3,
                                                ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: TextField(
                                                        key: const ValueKey(
                                                          'host-import-text-field',
                                                        ),
                                                        controller:
                                                            _importController,
                                                        minLines: 1,
                                                        maxLines: 2,
                                                        decoration:
                                                            const InputDecoration(
                                                              hintText:
                                                                  '粘贴链接或配对文本',
                                                            ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: tokens.space2,
                                                    ),
                                                    OutlinedButton(
                                                      key: const ValueKey(
                                                        'host-parse-import-button',
                                                      ),
                                                      onPressed:
                                                          _parseImportField,
                                                      child: const Text('解析'),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                      _label(tokens, '其他网络地址（可选）'),
                                      SizedBox(height: tokens.space2),
                                      GatewayAddressField(
                                        fieldKey: const ValueKey(
                                          'host-public-url-field',
                                        ),
                                        controller: _publicController,
                                        addressProbe: widget.addressProbe,
                                        previewKey: const ValueKey(
                                          'host-public-url-preview',
                                        ),
                                        statusKey: const ValueKey(
                                          'host-public-url-probe-status',
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: '例如 home.example.com',
                                        ),
                                      ),
                                      if (_mode == HostMode.direct) ...[
                                        SizedBox(height: tokens.space4),
                                        _label(tokens, '连接密钥（可选）'),
                                        SizedBox(height: tokens.space2),
                                        TextField(
                                          key: const ValueKey(
                                            'host-token-field',
                                          ),
                                          controller: _tokenController,
                                          obscureText: _obscureToken,
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          decoration: InputDecoration(
                                            hintText: _existing != null
                                                ? '已保存密钥，留空表示保留'
                                                : '粘贴或填写连接密钥',
                                            suffixIcon: IconButton(
                                              key: const ValueKey(
                                                'host-token-visibility-toggle',
                                              ),
                                              tooltip: _obscureToken
                                                  ? '显示密钥'
                                                  : '隐藏密钥',
                                              onPressed: () => setState(
                                                () => _obscureToken =
                                                    !_obscureToken,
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
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        SizedBox(height: tokens.space4),
                        if (_probeResult != null) ...[
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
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
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _probeResult!.ok
                                        ? tokens.success
                                        : tokens.danger,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                SizedBox(width: tokens.space2),
                                Expanded(
                                  child: Text(
                                    _probeDisplayText(_probeResult!),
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
                            friendlyHostError(_errorMessage!),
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
                                    Text(_testing ? '检查中…' : '检查连接'),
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
                        Row(
                          children: [
                            Icon(
                              KimiIcons.shieldCheck,
                              size: 15,
                              color: tokens.textTertiary,
                            ),
                            SizedBox(width: tokens.space2),
                            Expanded(
                              child: Text(
                                '连接密钥只保存在系统安全存储中',
                                style: TextStyle(
                                  color: tokens.textTertiary,
                                  fontSize: tokens.fontXs,
                                ),
                              ),
                            ),
                          ],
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

class _QuickImportRow extends StatelessWidget {
  const _QuickImportRow({
    required this.scanning,
    required this.onScan,
    required this.onPaste,
    required this.onTextImport,
  });

  final bool scanning;
  final VoidCallback onScan;
  final VoidCallback onPaste;
  final VoidCallback onTextImport;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Wrap(
      spacing: tokens.space2,
      runSpacing: tokens.space2,
      children: [
        _ImportPill(
          key: const ValueKey('host-scan-qr-button'),
          icon: KimiIcons.scanLine,
          label: '扫码',
          onTap: scanning ? null : onScan,
        ),
        _ImportPill(
          key: const ValueKey('host-import-clipboard-button'),
          icon: KimiIcons.clipboard,
          label: '粘贴导入',
          onTap: onPaste,
        ),
        _ImportPill(
          key: const ValueKey('host-import-text-toggle'),
          icon: Icons.keyboard_alt_outlined,
          label: '文本导入',
          onTap: onTextImport,
        ),
      ],
    );
  }
}

class _ImportPill extends StatelessWidget {
  const _ImportPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: tokens.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusPill),
        side: BorderSide(color: tokens.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.space3,
            vertical: tokens.space2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: tokens.brand),
              SizedBox(width: tokens.space1 + 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: tokens.fontSm,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreOptionsToggle extends StatelessWidget {
  const _MoreOptionsToggle({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('host-more-options-toggle'),
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: tokens.space1),
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 16, color: tokens.textSecondary),
              SizedBox(width: tokens.space2),
              Expanded(
                child: Text(
                  '更多选项',
                  style: TextStyle(
                    fontSize: tokens.fontSm,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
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
                label: hostModeLabelZh(HostMode.gateway),
                hint: hostModeHintZh(HostMode.gateway),
                icon: Icons.hub_outlined,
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
                label: hostModeLabelZh(HostMode.direct),
                hint: hostModeHintZh(HostMode.direct),
                icon: Icons.bolt_outlined,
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
    required this.hint,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(tokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(vertical: tokens.space2),
          decoration: BoxDecoration(
            color: selected ? tokens.bgElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            border: Border.all(
              color: selected ? tokens.brand : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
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
              SizedBox(height: 2),
              Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: selected ? tokens.brand : tokens.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
