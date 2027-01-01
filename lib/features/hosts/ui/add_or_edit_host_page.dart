import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../l10n/l10n.dart';
import '../data/host_service.dart';
import '../domain/host_address_selector.dart';
import '../domain/host_import_parser.dart';
import '../domain/address_autofill.dart';
import '../domain/connection_qr_parser.dart';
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
    final l10n = L10n.of(context);
    final tokens = KimiTokens.of(context);
    return MuseScaffold(
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    tokens.space4,
                    tokens.space2,
                    tokens.space4,
                    tokens.space2,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      hostId == null
                          ? l10n.hostAddComputer
                          : l10n.hostEditComputer,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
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
          ],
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
    final l10n = L10n.of(context);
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
                    l10n.hostAddComputer,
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
    useRootNavigator: true,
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
  String _quickSelected = 'scan';
  AppHostProfile? _existing;
  String? _errorMessage;
  AppHostProfile? _duplicateHost;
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
        _errorMessage = L10n.of(context).hostLoadFailed;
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

  bool _dispatchConnectionPayload(ConnectionQrPayload payload) {
    if (!payload.isBootstrap && !payload.isInvite) return false;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final hostId = widget.hostId?.trim() ?? '';
      final params = <String, String>{
        'tab': payload.isBootstrap ? 'bootstrap' : 'invite',
        if (hostId.isNotEmpty) 'hostId': hostId,
        if (payload.baseUrl.isNotEmpty) 'baseUrl': payload.baseUrl,
        if (payload.isBootstrap)
          'token': payload.token ?? ''
        else
          'code': payload.inviteCode ?? '',
        'returnTo': '/hosts',
      };
      router.push(Uri(path: '/login', queryParameters: params).toString());
      return true;
    }
    if (payload.isInvite) {
      final baseUrl = payload.baseUrl;
      final code = payload.inviteCode ?? '';
      final callback = widget.onInviteLink;
      if (callback != null) {
        setState(() {
          _errorMessage = null;
          _importNotice = L10n.of(context).hostImportInviteRedirect;
        });
        callback(baseUrl, code);
      } else {
        setState(() {
          _errorMessage = null;
          _importNotice = L10n.of(context).hostImportInviteCode(code);
        });
      }
      return true;
    }
    return false;
  }

  void _applyImportText(String raw) {
    if (!mounted) return;
    final l10n = L10n.of(context);
    final payload = parseConnectionQrPayload(raw);
    if (payload != null && _dispatchConnectionPayload(payload)) return;
    try {
      final result = parseHostImportText(raw);
      if (result.isInvite) {
        final url = result.inviteUrl ?? '';
        final code = result.inviteCode ?? '';
        if (widget.onInviteLink != null) {
          setState(() {
            _errorMessage = null;
            _importNotice = l10n.hostImportInviteRedirect;
          });
          widget.onInviteLink!(url, code);
        } else {
          setState(() {
            _errorMessage = null;
            _importNotice = l10n.hostImportInviteCode(code);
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
        _importNotice = l10n.hostImportFilled;
      });
    } on FormatException catch (error) {
      setState(() {
        _errorMessage = _humanizeImportText(error.message);
        _importNotice = null;
      });
    }
  }

  void _handleQuickScan() {
    if (_scanning) return;
    if (_quickSelected != 'scan') {
      setState(() => _quickSelected = 'scan');
    }
    _scanQr();
  }

  void _handleQuickPaste() {
    if (_quickSelected != 'paste') {
      setState(() => _quickSelected = 'paste');
    }
    _importFromClipboard();
  }

  void _handleQuickTextImport() {
    setState(() {
      _quickSelected = 'text';
      final next = !(_moreExpanded && _importExpanded);
      _moreExpanded = next;
      _importExpanded = next;
    });
  }

  void _parseImportField() {
    final raw = _importController.text;
    if (raw.trim().isEmpty) {
      setState(() => _errorMessage = L10n.of(context).hostImportEmptyInput);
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
      setState(() => _errorMessage = L10n.of(context).hostClipboardNoImport);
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
          _importNotice = L10n.of(context).hostScanCancelledManual;
        });
        return;
      }
      final trimmed = raw.trim();
      final payload = parseConnectionQrPayload(trimmed);
      final importText = _scanImportText(trimmed, payload);
      _importController.text = importText;
      _applyImportText(importText);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importNotice = L10n.of(context).hostCameraUnavailable;
      });
    } finally {
      _scanning = false;
    }
  }

  String _scanImportText(String trimmed, ConnectionQrPayload? payload) {
    if (payload == null || !payload.isAddress) return trimmed;
    if (!trimmed.toLowerCase().contains('://')) return payload.baseUrl;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return trimmed;
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (path == '/connect' && payload.baseUrl.isNotEmpty) {
      return payload.baseUrl;
    }
    return trimmed;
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
      setState(() => _errorMessage = L10n.of(context).hostTestConnectionFailed);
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
    final l10n = L10n.of(context);
    if (mounted) {
      setState(() {
        _saving = true;
        _errorMessage = null;
        _duplicateHost = null;
        _importNotice = null;
      });
    }
    try {
      final lanText = _normalizeField(_lanController.text);
      final pubText = _normalizeField(_publicController.text);
      if (lanText.isEmpty && pubText.isEmpty) {
        throw FormatException(l10n.hostErrorMissingAddress);
      }
      final tokenText = _tokenController.text.trim();
      if (_mode == HostMode.direct && tokenText.isEmpty && _existing == null) {
        throw FormatException(l10n.hostErrorMissingKey);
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
    } on DuplicateHostException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
          _duplicateHost = error.existingHost;
        });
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
        setState(() => _errorMessage = l10n.hostSaveFailed);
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

  void _openDuplicateHost(AppHostProfile host) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/hosts/detail/${host.hostId}');
    } else {
      Navigator.of(context).pop(host);
    }
  }

  String _probeDisplayText(
    HostConnectionTestResult result,
    AppLocalizations l10n,
  ) {
    if (result.ok) {
      final latency = result.latencyMs ?? result.preferredProbe?.latencyMs ?? 0;
      return l10n.hostProbeOkLatency(latency);
    }
    return friendlyHostError(
      result.message,
      fallback: l10n.hostProbeFailedFallback,
    );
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
    final l10n = L10n.of(context);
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
                          selected: _quickSelected,
                          scanning: _scanning,
                          onScan: _handleQuickScan,
                          onPaste: _handleQuickPaste,
                          onTextImport: _handleQuickTextImport,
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
                        _label(tokens, l10n.hostNameLabel),
                        SizedBox(height: tokens.space2),
                        TextField(
                          key: const ValueKey('host-name-field'),
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: l10n.hostNameHint,
                          ),
                        ),
                        SizedBox(height: tokens.space4),
                        _label(tokens, l10n.hostConnectionModeLabel),
                        SizedBox(height: tokens.space2),
                        _ModeSelector(mode: _mode, onChanged: _setMode),
                        SizedBox(height: tokens.space4),
                        _label(tokens, l10n.hostAddressLabel),
                        SizedBox(height: tokens.space2),
                        GatewayAddressField(
                          fieldKey: const ValueKey('host-lan-url-field'),
                          controller: _lanController,
                          onChanged: (_) {
                            if (_duplicateHost != null && mounted) {
                              setState(() => _duplicateHost = null);
                            }
                          },
                          addressProbe: widget.addressProbe,
                          previewKey: const ValueKey('host-lan-url-preview'),
                          statusKey: const ValueKey(
                            'host-lan-url-probe-status',
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.hostAddressHint,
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
                                                            InputDecoration(
                                                              hintText: l10n
                                                                  .hostImportHint,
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
                                                      child: Text(
                                                        l10n.hostParseAction,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                      _label(
                                        tokens,
                                        l10n.hostOtherAddressLabel,
                                      ),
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
                                        decoration: InputDecoration(
                                          hintText: l10n.hostOtherAddressHint,
                                        ),
                                      ),
                                      if (_mode == HostMode.direct) ...[
                                        SizedBox(height: tokens.space4),
                                        _label(
                                          tokens,
                                          l10n.hostConnectionKeyLabel,
                                        ),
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
                                                ? l10n.hostKeySavedHint
                                                : l10n.hostKeyHint,
                                            suffixIcon: IconButton(
                                              key: const ValueKey(
                                                'host-token-visibility-toggle',
                                              ),
                                              tooltip: _obscureToken
                                                  ? l10n.hostShowKey
                                                  : l10n.hostHideKey,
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
                                    _probeDisplayText(_probeResult!, l10n),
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
                          if (_duplicateHost != null) ...[
                            SizedBox(height: tokens.space2),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                key: const ValueKey(
                                  'host-open-existing-duplicate-button',
                                ),
                                onPressed: () =>
                                    _openDuplicateHost(_duplicateHost!),
                                icon: const Icon(
                                  Icons.computer_outlined,
                                  size: 18,
                                ),
                                label: Text(l10n.hostViewExistingComputer),
                              ),
                            ),
                          ],
                          SizedBox(height: tokens.space3),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                key: const ValueKey('host-test-button'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: tokens.bgElevated,
                                  foregroundColor: tokens.textPrimary,
                                  disabledBackgroundColor:
                                      _hostButtonDisabledBg(tokens),
                                  disabledForegroundColor: tokens.textTertiary,
                                  minimumSize: const Size.fromHeight(48),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: tokens.space3,
                                  ),
                                  elevation: 0,
                                  shape: _hostButtonShape,
                                ),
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
                                          color: tokens.textTertiary,
                                        ),
                                      )
                                    else
                                      const Icon(KimiIcons.wifi, size: 18),
                                    SizedBox(width: tokens.space2),
                                    Flexible(
                                      child: Text(
                                        _testing
                                            ? l10n.hostChecking
                                            : l10n.hostCheckConnection,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: tokens.space3),
                            Expanded(
                              child: FilledButton(
                                key: const ValueKey('save-host-button'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: tokens.brand,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      _hostButtonDisabledBg(tokens),
                                  disabledForegroundColor: tokens.textTertiary,
                                  minimumSize: const Size.fromHeight(48),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: tokens.space3,
                                  ),
                                  elevation: 0,
                                  shape: _hostButtonShape,
                                ),
                                onPressed: _saving ? null : _save,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_saving)
                                      SizedBox(
                                        key: const ValueKey(
                                          'save-host-progress',
                                        ),
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: tokens.textTertiary,
                                        ),
                                      )
                                    else
                                      const Icon(KimiIcons.check, size: 18),
                                    SizedBox(width: tokens.space2),
                                    Flexible(
                                      child: Text(
                                        _saving
                                            ? l10n.hostSaving
                                            : l10n.commonSave,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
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
                                l10n.hostKeyStorageHint,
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

  static final RoundedSuperellipseBorder _hostButtonShape =
      RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide.none,
      );

  Color _hostButtonDisabledBg(KimiTokens tokens) {
    return Color.alphaBlend(
      tokens.textPrimary.withValues(alpha: 0.06),
      tokens.bgCanvas,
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
    required this.selected,
    required this.scanning,
    required this.onScan,
    required this.onPaste,
    required this.onTextImport,
  });

  final String selected;
  final bool scanning;
  final VoidCallback onScan;
  final VoidCallback onPaste;
  final VoidCallback onTextImport;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SpringSegmented<String>(
      height: 46,
      allowReselect: true,
      options: <SegmentOption<String>>[
        SegmentOption<String>(
          value: 'scan',
          key: const ValueKey('host-scan-qr-button'),
          label: l10n.hostQuickScan,
          icon: KimiIcons.scanLine,
        ),
        SegmentOption<String>(
          value: 'paste',
          key: const ValueKey('host-import-clipboard-button'),
          label: l10n.hostQuickPasteImport,
          icon: KimiIcons.clipboard,
        ),
        SegmentOption<String>(
          value: 'text',
          key: const ValueKey('host-import-text-toggle'),
          label: l10n.hostQuickTextImport,
          icon: Icons.keyboard_alt_outlined,
        ),
      ],
      selected: selected,
      onChanged: (value) {
        switch (value) {
          case 'scan':
            onScan();
          case 'paste':
            onPaste();
          case 'text':
            onTextImport();
        }
      },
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
                  L10n.of(context).hostMoreOptions,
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
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SpringSegmented<HostMode>(
          height: 46,
          options: <SegmentOption<HostMode>>[
            SegmentOption<HostMode>(
              value: HostMode.gateway,
              key: const ValueKey('host-mode-gateway'),
              label: hostModeLabel(HostMode.gateway, l10n),
              icon: Icons.hub_outlined,
            ),
            SegmentOption<HostMode>(
              value: HostMode.direct,
              key: const ValueKey('host-mode-direct'),
              label: hostModeLabel(HostMode.direct, l10n),
              icon: Icons.bolt_outlined,
            ),
          ],
          selected: mode,
          onChanged: onChanged,
        ),
        SizedBox(height: tokens.space2),
        Padding(
          padding: EdgeInsets.only(left: tokens.space1),
          child: Text(
            hostModeHint(mode, l10n),
            style: TextStyle(
              fontSize: tokens.fontXs,
              color: tokens.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}
