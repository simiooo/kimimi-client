import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../hosts/domain/address_autofill.dart';
import '../../hosts/ui/gateway_address_field.dart';
import '../data/auth_providers.dart';
import '../domain/auth_error_messages.dart';
import '../domain/auth_models.dart';
import '../domain/bootstrap_link.dart';
import 'auth_form_widgets.dart';

/// 首次初始化管理员页（一次性初始化码）。
///
/// [embedded] 为 true 时由统一认证页承载：不渲染外层 Scaffold/品牌头部。
class BootstrapAdminPage extends ConsumerStatefulWidget {
  const BootstrapAdminPage({
    super.key,
    this.hostId = 'default',
    this.initialGatewayUrl = '',
    this.initialBootstrapToken = '',
    this.sessionManager,
    this.onAuthenticated,
    this.onBack,
    this.readClipboard,
    this.onScanCode,
    this.embedded = false,
    this.addressProbe,
    this.onGatewayUrlChanged,
  });

  final String hostId;
  final String initialGatewayUrl;
  final String initialBootstrapToken;
  final AuthSessionManager? sessionManager;
  final ValueChanged<AuthSessionData>? onAuthenticated;
  final VoidCallback? onBack;
  final Future<String?> Function()? readClipboard;
  final Future<String?> Function(BuildContext context)? onScanCode;
  final bool embedded;
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;
  final ValueChanged<String>? onGatewayUrlChanged;

  @override
  ConsumerState<BootstrapAdminPage> createState() => _BootstrapAdminPageState();
}

class _BootstrapAdminPageState extends ConsumerState<BootstrapAdminPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _gatewayController;
  late final TextEditingController _tokenController;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscureToken = true;
  bool _obscurePassword = true;
  bool _inFlight = false;
  bool _submitting = false;
  String? _errorMessage;

  AuthSessionManager get _manager =>
      widget.sessionManager ?? ref.read(authSessionManagerProvider);

  @override
  void initState() {
    super.initState();
    _gatewayController = TextEditingController(text: widget.initialGatewayUrl);
    _gatewayController.addListener(_onGatewayChanged);
    _tokenController = TextEditingController(
      text: widget.initialBootstrapToken.trim(),
    );
  }

  @override
  void dispose() {
    _gatewayController.removeListener(_onGatewayChanged);
    _gatewayController.dispose();
    _tokenController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _onGatewayChanged() {
    widget.onGatewayUrlChanged?.call(_gatewayController.text);
  }

  Future<void> _pasteToken() async {
    final reader = widget.readClipboard ?? _readClipboardDefault;
    String? text;
    try {
      text = await reader();
    } catch (_) {
      text = null;
    }
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      setState(() => _errorMessage = '剪贴板中没有可粘贴的内容');
      return;
    }
    _applyScannedOrPasted(text);
  }

  void _applyScannedOrPasted(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    if (isBootstrapLink(trimmed)) {
      try {
        final parsed = parseBootstrapLink(trimmed);
        setState(() {
          _tokenController.text = parsed.token;
          if (parsed.baseUrl != null && parsed.baseUrl!.isNotEmpty) {
            _gatewayController.text = parsed.baseUrl!;
          }
          _errorMessage = null;
        });
      } on FormatException catch (error) {
        setState(() => _errorMessage = error.message);
      }
      return;
    }
    setState(() {
      _tokenController.text = extractBootstrapCode(trimmed);
      _errorMessage = null;
    });
  }

  Future<void> _scanToken() async {
    final scanner = widget.onScanCode;
    if (scanner == null) return;
    String? raw;
    try {
      raw = await scanner(context);
    } catch (_) {
      raw = null;
    }
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    _applyScannedOrPasted(raw);
  }

  Future<String?> _readClipboardDefault() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  Future<void> _submit() async {
    if (_inFlight) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    _inFlight = true;
    if (mounted) {
      setState(() {
        _submitting = true;
        _errorMessage = null;
      });
    }
    try {
      final rawUrl = _gatewayController.text.trim();
      final baseUrl = rawUrl.isEmpty
          ? ''
          : normalizeGatewayAddressInput(rawUrl);
      final session = await _manager.bootstrap(
        hostId: widget.hostId,
        baseUrl: baseUrl,
        token: sanitizeBootstrapCodeForSubmit(_tokenController.text),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      // 初始化成功后立即清掉输入框中的一次性初始化码，且绝不展示到 UI。
      _tokenController.clear();
      widget.onAuthenticated?.call(session);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyAuthError(
          error,
          unauthorizedMessage: '初始化码不对或已失效',
        );
      });
    } finally {
      _inFlight = false;
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Widget _compactIconButton({
    Key? key,
    required String tooltip,
    required VoidCallback onPressed,
    required IconData icon,
    double size = 18,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
      icon: Icon(icon, size: size),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final content = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.embedded) ...[
            const AuthBrandHeader(
              title: '初始化这台电脑',
              subtitle: '首次使用需要设置一个管理员账号。',
              icon: KimiIcons.shieldCheck,
            ),
            SizedBox(height: tokens.space6),
          ],
          const AuthFieldLabel('连接地址'),
          GatewayAddressField(
            asFormField: true,
            fieldKey: const ValueKey('bootstrap-gateway-url-field'),
            controller: _gatewayController,
            enabled: !_submitting,
            textInputAction: TextInputAction.next,
            addressProbe: widget.addressProbe,
            previewKey: const ValueKey('bootstrap-gateway-url-preview'),
            statusKey: const ValueKey('bootstrap-gateway-url-probe-status'),
            decoration: const InputDecoration(
              hintText: 'http://192.168.31.47:18800',
              prefixIcon: Icon(KimiIcons.globe, size: 18),
            ),
            validator: (value) {
              final text = (value ?? '').trim();
              if (text.isEmpty) return null;
              try {
                normalizeGatewayAddressInput(text);
                return null;
              } on FormatException catch (error) {
                return error.message;
              }
            },
          ),
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('初始化码'),
          TextFormField(
            key: const ValueKey('bootstrap-token-field'),
            controller: _tokenController,
            obscureText: _obscureToken,
            keyboardType: TextInputType.visiblePassword,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              hintText: '电脑屏幕上显示的 8 位码，如 K7M9-2Q4X',
              prefixIcon: const Icon(KimiIcons.keyRound, size: 18),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onScanCode != null)
                    _compactIconButton(
                      key: const ValueKey('bootstrap-token-scan-button'),
                      tooltip: '扫码填入初始化码',
                      onPressed: _scanToken,
                      icon: Icons.qr_code_scanner_rounded,
                      size: 17,
                    ),
                  _compactIconButton(
                    key: const ValueKey('bootstrap-token-paste-button'),
                    tooltip: '从剪贴板粘贴',
                    onPressed: _pasteToken,
                    icon: KimiIcons.clipboard,
                    size: 16,
                  ),
                  _compactIconButton(
                    key: const ValueKey('bootstrap-token-visibility-toggle'),
                    tooltip: _obscureToken ? '显示初始化码' : '隐藏初始化码',
                    onPressed: () =>
                        setState(() => _obscureToken = !_obscureToken),
                    icon: _obscureToken ? KimiIcons.eye : KimiIcons.eyeOff,
                    size: 18,
                  ),
                ],
              ),
            ),
            validator: (value) => validateBootstrapCodeInput(value ?? ''),
          ),
          Padding(
            padding: EdgeInsets.only(top: 6, left: 2),
            child: Text(
              '也可直接扫码或粘贴，不区分大小写',
              key: const ValueKey('bootstrap-token-hint'),
              style: TextStyle(
                fontSize: tokens.fontXs,
                color: tokens.textTertiary,
                fontFamilyFallback: kimiFontFallback,
              ),
            ),
          ),
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('管理员用户名'),
          TextFormField(
            key: const ValueKey('bootstrap-username-field'),
            controller: _usernameController,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: '例如：admin',
              prefixIcon: Icon(KimiIcons.user, size: 18),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return '请输入管理员用户名';
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('密码（至少 8 位）'),
          TextFormField(
            key: const ValueKey('bootstrap-password-field'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintText: '至少 8 位',
              prefixIcon: const Icon(KimiIcons.lock, size: 18),
              suffixIcon: IconButton(
                key: const ValueKey('bootstrap-password-visibility-toggle'),
                tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword ? KimiIcons.eye : KimiIcons.eyeOff,
                  size: 18,
                ),
              ),
            ),
            validator: (value) {
              final text = value ?? '';
              if (text.isEmpty) return '请输入密码';
              if (text.length < 8) return '密码至少需要 8 位';
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('确认密码'),
          TextFormField(
            key: const ValueKey('bootstrap-confirm-password-field'),
            controller: _confirmController,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              hintText: '再次输入密码',
              prefixIcon: Icon(KimiIcons.lock, size: 18),
            ),
            validator: (value) {
              if ((value ?? '').isEmpty) return '请再次输入密码';
              if (value != _passwordController.text) {
                return '两次输入的密码不一致';
              }
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          if (_errorMessage != null) ...[
            AuthErrorBanner(
              message: _errorMessage!,
              textKey: const ValueKey('bootstrap-error-text'),
            ),
            SizedBox(height: tokens.space3),
          ],
          AuthSubmitButton(
            buttonKey: const ValueKey('bootstrap-submit-button'),
            label: '完成初始化',
            loadingLabel: '初始化中…',
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return AuthPageShell(
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: content,
    );
  }
}
