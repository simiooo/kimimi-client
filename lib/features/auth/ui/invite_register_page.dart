import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../hosts/domain/address_autofill.dart';
import '../../hosts/ui/gateway_address_field.dart';
import '../data/auth_providers.dart';
import '../domain/auth_error_messages.dart';
import '../domain/auth_models.dart';
import '../domain/invite_link.dart';
import 'auth_form_widgets.dart';

/// 使用邀请码注册新账号页（支持从 `kimiapp://invite` 链接自动填入）。
///
/// [embedded] 为 true 时由统一认证页承载：不渲染外层 Scaffold/品牌头部。
class InviteRegisterPage extends ConsumerStatefulWidget {
  const InviteRegisterPage({
    super.key,
    this.hostId = 'default',
    this.initialInviteLinkOrCode = '',
    this.initialGatewayUrl = '',
    this.sessionManager,
    this.onAuthenticated,
    this.onBack,
    this.embedded = false,
    this.addressProbe,
    this.onGatewayUrlChanged,
  });

  final String hostId;

  /// 可为纯邀请码或 `kimiapp://invite?url=...&code=...` 链接。
  final String initialInviteLinkOrCode;
  final String initialGatewayUrl;
  final AuthSessionManager? sessionManager;
  final ValueChanged<AuthSessionData>? onAuthenticated;
  final VoidCallback? onBack;
  final bool embedded;
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;
  final ValueChanged<String>? onGatewayUrlChanged;

  @override
  ConsumerState<InviteRegisterPage> createState() => _InviteRegisterPageState();
}

class _InviteRegisterPageState extends ConsumerState<InviteRegisterPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _inviteCodeController = TextEditingController();
  late final TextEditingController _gatewayController;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _inFlight = false;
  bool _submitting = false;
  String? _errorMessage;
  String? _prefillNotice;

  AuthSessionManager get _manager =>
      widget.sessionManager ?? ref.read(authSessionManagerProvider);

  @override
  void initState() {
    super.initState();
    _gatewayController = TextEditingController(text: widget.initialGatewayUrl);
    _gatewayController.addListener(_onGatewayChanged);
    final rawInvite = widget.initialInviteLinkOrCode.trim();
    if (rawInvite.isNotEmpty) {
      try {
        final parsed = parseInviteLink(rawInvite);
        _inviteCodeController.text = parsed.code;
        if (parsed.hasBaseUrl) {
          _gatewayController.text = parsed.baseUrl!;
          _prefillNotice = '已从邀请链接识别连接地址与邀请码';
        } else {
          _prefillNotice = '已填入邀请码';
        }
      } on FormatException catch (error) {
        _errorMessage = error.message;
      }
    }
  }

  @override
  void dispose() {
    _gatewayController.removeListener(_onGatewayChanged);
    _gatewayController.dispose();
    _inviteCodeController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _onGatewayChanged() {
    widget.onGatewayUrlChanged?.call(_gatewayController.text);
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
      final session = await _manager.registerWithInvite(
        hostId: widget.hostId,
        baseUrl: baseUrl,
        inviteCode: extractInviteCode(_inviteCodeController.text),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      widget.onAuthenticated?.call(session);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyAuthError(
          error,
          unauthorizedMessage: '邀请码无效或已过期',
          fallbackMessage: '注册失败，请检查邀请码是否有效',
        );
      });
    } finally {
      _inFlight = false;
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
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
              title: '使用邀请码注册',
              subtitle: '向管理员索取邀请码，或直接粘贴邀请链接自动填入连接地址与邀请码。',
              icon: KimiIcons.userPlus,
            ),
            SizedBox(height: tokens.space6),
          ],
          const AuthFieldLabel('邀请码'),
          TextFormField(
            key: const ValueKey('invite-code-field'),
            controller: _inviteCodeController,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: '邀请码或粘贴邀请链接',
              prefixIcon: Icon(KimiIcons.keyRound, size: 18),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return '请输入邀请码';
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('连接地址'),
          GatewayAddressField(
            asFormField: true,
            fieldKey: const ValueKey('invite-gateway-url-field'),
            controller: _gatewayController,
            enabled: !_submitting,
            textInputAction: TextInputAction.next,
            addressProbe: widget.addressProbe,
            previewKey: const ValueKey('invite-gateway-url-preview'),
            statusKey: const ValueKey('invite-gateway-url-probe-status'),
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
          if (_prefillNotice != null) ...[
            SizedBox(height: tokens.space2),
            Text(
              _prefillNotice!,
              key: const ValueKey('invite-prefill-notice'),
              style: TextStyle(color: tokens.success, fontSize: tokens.fontSm),
            ),
          ],
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('用户名'),
          TextFormField(
            key: const ValueKey('invite-username-field'),
            controller: _usernameController,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: '设置你的用户名',
              prefixIcon: Icon(KimiIcons.user, size: 18),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) return '请输入用户名';
              return null;
            },
          ),
          SizedBox(height: tokens.space4),
          const AuthFieldLabel('密码（至少 8 位）'),
          TextFormField(
            key: const ValueKey('invite-password-field'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintText: '至少 8 位',
              prefixIcon: const Icon(KimiIcons.lock, size: 18),
              suffixIcon: IconButton(
                key: const ValueKey('invite-password-visibility-toggle'),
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
            key: const ValueKey('invite-confirm-password-field'),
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
              textKey: const ValueKey('invite-error-text'),
            ),
            SizedBox(height: tokens.space3),
          ],
          AuthSubmitButton(
            buttonKey: const ValueKey('invite-submit-button'),
            label: '注册并登录',
            loadingLabel: '注册中…',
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
