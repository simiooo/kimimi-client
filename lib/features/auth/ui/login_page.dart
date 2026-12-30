import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../../hosts/domain/address_autofill.dart';
import '../../hosts/ui/gateway_address_field.dart';
import '../data/auth_providers.dart';
import '../domain/auth_error_messages.dart';
import '../domain/auth_models.dart';
import 'auth_form_widgets.dart';
import 'bootstrap_admin_page.dart';
import 'invite_register_page.dart';

/// 登录页：品牌头部 + 连接地址（可预填/修改）+ 用户名密码 + 行内错误。
///
/// [embedded] 为 true 时由统一认证页 [AuthFlowPage] 承载：不渲染外层
/// Scaffold/品牌头部与跨页跳转按钮，只保留表单本身。
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({
    super.key,
    this.hostId = 'default',
    this.initialGatewayUrl = '',
    this.gatewayUrlEditable = true,
    this.sessionManager,
    this.onAuthenticated,
    this.onOpenBootstrap,
    this.onOpenInvite,
    this.embedded = false,
    this.addressProbe,
    this.onGatewayUrlChanged,
  });

  final String hostId;
  final String initialGatewayUrl;
  final bool gatewayUrlEditable;

  /// 测试可直接注入；为空时读取 [authSessionManagerProvider]。
  final AuthSessionManager? sessionManager;
  final ValueChanged<AuthSessionData>? onAuthenticated;
  final VoidCallback? onOpenBootstrap;
  final VoidCallback? onOpenInvite;
  final bool embedded;

  /// 地址输入防抖连通校验（为空时不发起网络探测）。
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;
  final ValueChanged<String>? onGatewayUrlChanged;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _gatewayController;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _inFlight = false;
  bool _submitting = false;
  String? _errorMessage;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  AuthSessionManager get _manager =>
      widget.sessionManager ?? ref.read(authSessionManagerProvider);

  @override
  void initState() {
    super.initState();
    _gatewayController = TextEditingController(text: widget.initialGatewayUrl);
    _gatewayController.addListener(_onGatewayChanged);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _gatewayController.removeListener(_onGatewayChanged);
    _gatewayController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onGatewayChanged() {
    widget.onGatewayUrlChanged?.call(_gatewayController.text);
  }

  Future<void> _submit() async {
    if (_inFlight || _cooldownSeconds > 0) return;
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
      final session = await _manager.login(
        hostId: widget.hostId,
        baseUrl: baseUrl,
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      widget.onAuthenticated?.call(session);
    } catch (error) {
      if (!mounted) return;
      final l10n = L10n.of(context);
      final message = friendlyAuthError(
        error,
        unauthorizedMessage: l10n.authErrorInvalidCredentials,
        networkMessage: l10n.authErrorNetwork,
        fallbackMessage: l10n.authErrorFallback,
      );
      setState(() => _errorMessage = message);
      if (isRateLimitedError(error)) {
        _startCooldown(authRetryAfterSeconds(error) ?? 5);
      }
    } finally {
      _inFlight = false;
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    final initial = seconds <= 0 ? 5 : seconds;
    if (!mounted) return;
    setState(() => _cooldownSeconds = initial);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _cooldownSeconds - 1;
      setState(() => _cooldownSeconds = next <= 0 ? 0 : next);
      if (next <= 0) {
        timer.cancel();
        _cooldownTimer = null;
      }
    });
  }

  void _openBootstrap() {
    final callback = widget.onOpenBootstrap;
    if (callback != null) {
      callback();
      return;
    }
    if (widget.embedded) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BootstrapAdminPage(
          hostId: widget.hostId,
          initialGatewayUrl: _gatewayController.text.trim(),
          sessionManager: _manager,
          onAuthenticated: widget.onAuthenticated,
        ),
      ),
    );
  }

  void _openInvite() {
    final callback = widget.onOpenInvite;
    if (callback != null) {
      callback();
      return;
    }
    if (widget.embedded) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InviteRegisterPage(
          hostId: widget.hostId,
          initialGatewayUrl: _gatewayController.text.trim(),
          sessionManager: _manager,
          onAuthenticated: widget.onAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final disabled = _submitting || _cooldownSeconds > 0;
    final content = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.embedded) ...[
            AuthBrandHeader(
              title: l10n.authFlowTitleLogin,
              subtitle: l10n.authFlowSubtitleLogin,
            ),
            SizedBox(height: tokens.space6),
          ],
          AuthFieldLabel(l10n.authAddressLabel),
          GatewayAddressField(
            asFormField: true,
            fieldKey: const ValueKey('login-gateway-url-field'),
            controller: _gatewayController,
            enabled: !_submitting,
            readOnly: !widget.gatewayUrlEditable,
            textInputAction: TextInputAction.next,
            addressProbe: widget.addressProbe,
            previewKey: const ValueKey('login-gateway-url-preview'),
            statusKey: const ValueKey('login-gateway-url-probe-status'),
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
          AuthFieldLabel(l10n.authUsernameLabel),
          TextFormField(
            key: const ValueKey('login-username-field'),
            controller: _usernameController,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: l10n.authUsernameHint,
              prefixIcon: Icon(KimiIcons.user, size: 18),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return l10n.authUsernameRequired;
              }
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          AuthFieldLabel(l10n.authPasswordLabel),
          TextFormField(
            key: const ValueKey('login-password-field'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: l10n.authPasswordHint,
              prefixIcon: const Icon(KimiIcons.lock, size: 18),
              suffixIcon: IconButton(
                key: const ValueKey('login-password-visibility-toggle'),
                tooltip: _obscurePassword
                    ? l10n.authShowPassword
                    : l10n.authHidePassword,
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword ? KimiIcons.eye : KimiIcons.eyeOff,
                  size: 18,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return l10n.authPasswordRequired;
              }
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          if (_errorMessage != null) ...[
            AuthErrorBanner(
              message: _errorMessage!,
              textKey: const ValueKey('login-error-text'),
            ),
            SizedBox(height: tokens.space3),
          ],
          AuthSubmitButton(
            buttonKey: const ValueKey('login-submit-button'),
            label: _cooldownSeconds > 0
                ? l10n.authRetryCountdown(_cooldownSeconds)
                : l10n.authLoginSubmit,
            loadingLabel: l10n.authLoginSubmitting,
            loading: _submitting,
            onPressed: disabled ? null : _submit,
          ),
          if (!widget.embedded) ...[
            SizedBox(height: tokens.space4),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    key: const ValueKey('login-open-bootstrap-button'),
                    onPressed: _submitting ? null : _openBootstrap,
                    child: Text(l10n.authLoginOpenBootstrap),
                  ),
                ),
                Container(width: 1, height: 16, color: tokens.borderSubtle),
                Expanded(
                  child: TextButton(
                    key: const ValueKey('login-open-invite-button'),
                    onPressed: _submitting ? null : _openInvite,
                    child: Text(l10n.authLoginOpenInvite),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    if (widget.embedded) return content;
    return AuthPageShell(child: content);
  }
}
