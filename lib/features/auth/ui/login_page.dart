import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../hosts/domain/host_import_parser.dart';
import '../data/auth_providers.dart';
import '../domain/auth_error_messages.dart';
import '../domain/auth_models.dart';
import 'auth_form_widgets.dart';
import 'bootstrap_admin_page.dart';
import 'invite_register_page.dart';

/// 登录页：品牌头部 + 网关地址（可预填/修改）+ 用户名密码 + 行内错误。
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
  });

  final String hostId;
  final String initialGatewayUrl;
  final bool gatewayUrlEditable;

  /// 测试可直接注入；为空时读取 [authSessionManagerProvider]。
  final AuthSessionManager? sessionManager;
  final ValueChanged<AuthSessionData>? onAuthenticated;
  final VoidCallback? onOpenBootstrap;
  final VoidCallback? onOpenInvite;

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
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _gatewayController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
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
      final baseUrl = rawUrl.isEmpty ? '' : normalizeBaseUrl(rawUrl);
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
      final message = friendlyAuthError(error);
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
    final disabled = _submitting || _cooldownSeconds > 0;
    return AuthPageShell(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthBrandHeader(
              title: 'Kimi 远程协同',
              subtitle: '登录到你的 Kimi 网关，随时与远程 CLI 协同工作。',
            ),
            SizedBox(height: tokens.space6),
            const AuthFieldLabel('网关地址'),
            TextFormField(
              key: const ValueKey('login-gateway-url-field'),
              controller: _gatewayController,
              readOnly: !widget.gatewayUrlEditable,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                hintText: 'http://192.168.31.47:18800',
                prefixIcon: Icon(KimiIcons.globe, size: 18),
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return null;
                try {
                  normalizeBaseUrl(text);
                  return null;
                } on FormatException catch (error) {
                  return error.message;
                }
              },
            ),
            SizedBox(height: tokens.space4),
            const AuthFieldLabel('用户名'),
            TextFormField(
              key: const ValueKey('login-username-field'),
              controller: _usernameController,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(
                hintText: '输入用户名',
                prefixIcon: Icon(KimiIcons.user, size: 18),
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) return '请输入用户名';
                return null;
              },
            ),
            SizedBox(height: tokens.space4),
            const AuthFieldLabel('密码'),
            TextFormField(
              key: const ValueKey('login-password-field'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: '输入密码',
                prefixIcon: const Icon(KimiIcons.lock, size: 18),
                suffixIcon: IconButton(
                  key: const ValueKey('login-password-visibility-toggle'),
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
                if (value == null || value.isEmpty) return '请输入密码';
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
              label: _cooldownSeconds > 0 ? '请 $_cooldownSeconds 秒后重试' : '登录',
              loadingLabel: '登录中…',
              loading: _submitting,
              onPressed: disabled ? null : _submit,
            ),
            SizedBox(height: tokens.space4),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    key: const ValueKey('login-open-bootstrap-button'),
                    onPressed: _submitting ? null : _openBootstrap,
                    child: const Text('首次使用初始化管理员'),
                  ),
                ),
                Container(width: 1, height: 16, color: tokens.borderSubtle),
                Expanded(
                  child: TextButton(
                    key: const ValueKey('login-open-invite-button'),
                    onPressed: _submitting ? null : _openInvite,
                    child: const Text('使用邀请码注册'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
