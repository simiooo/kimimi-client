import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../l10n/l10n.dart';
import '../domain/address_autofill.dart';

enum _AddressProbeState { idle, probing, ok, fail }

/// 地址连通探测状态（供外层预览卡同步展示真实状态）。
enum AddressProbeStatus { idle, probing, ok, fail }

/// 电脑连接地址输入框：本地实时补全预览 + 防抖自动连通校验。
///
/// [addressProbe] 为空时只显示本地补全预览、绝不发起网络探测（widget 单测与
/// 未接生产 probe 的页面默认走这条路径）；生产装配处再传入真实探测实现。
class GatewayAddressField extends StatefulWidget {
  const GatewayAddressField({
    super.key,
    required this.fieldKey,
    required this.controller,
    this.focusNode,
    this.asFormField = false,
    this.decoration = const InputDecoration(),
    this.validator,
    this.enabled = true,
    this.readOnly = false,
    this.textInputAction,
    this.onFieldSubmitted,
    this.onChanged,
    this.onProbeStateChanged,
    this.addressProbe,
    this.previewKey,
    this.statusKey,
    this.probeDebounce = const Duration(milliseconds: 500),
  });

  final Key fieldKey;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool asFormField;
  final InputDecoration decoration;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final bool readOnly;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final ValueChanged<AddressProbeStatus>? onProbeStateChanged;
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;
  final Key? previewKey;
  final Key? statusKey;
  final Duration probeDebounce;

  @override
  State<GatewayAddressField> createState() => _GatewayAddressFieldState();
}

class _GatewayAddressFieldState extends State<GatewayAddressField> {
  Timer? _debounce;
  FocusNode? _ownedFocusNode;
  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());
  int _probeSeq = 0;
  String? _normalized;
  String? _lastProbed;
  _AddressProbeState _probeState = _AddressProbeState.idle;

  @override
  void initState() {
    super.initState();
    _normalized = tryNormalizeGatewayAddressInput(widget.controller.text);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant GatewayAddressField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _normalized = tryNormalizeGatewayAddressInput(widget.controller.text);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _probeSeq++;
    widget.controller.removeListener(_onControllerChanged);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _notifyProbeStatus([AddressProbeStatus? override]) {
    final cb = widget.onProbeStateChanged;
    if (cb == null) return;
    final status =
        override ??
        switch (_probeState) {
          _AddressProbeState.idle => AddressProbeStatus.idle,
          _AddressProbeState.probing => AddressProbeStatus.probing,
          _AddressProbeState.ok => AddressProbeStatus.ok,
          _AddressProbeState.fail => AddressProbeStatus.fail,
        };
    cb(status);
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final raw = widget.controller.text;
    final normalized = tryNormalizeGatewayAddressInput(raw);
    widget.onChanged?.call(raw);
    _debounce?.cancel();
    if (normalized == _normalized) {
      if (mounted) setState(() {});
      return;
    }
    if (widget.addressProbe == null) {
      setState(() {
        _normalized = normalized;
        _probeState = _AddressProbeState.idle;
      });
      _notifyProbeStatus(AddressProbeStatus.idle);
      return;
    }
    if (normalized == null) {
      _probeSeq++;
      setState(() {
        _normalized = null;
        _lastProbed = null;
        _probeState = _AddressProbeState.idle;
      });
      _notifyProbeStatus(AddressProbeStatus.idle);
      return;
    }
    if (normalized == _lastProbed) {
      setState(() => _normalized = normalized);
      return;
    }
    setState(() {
      _normalized = normalized;
      _probeState = _AddressProbeState.idle;
    });
    _notifyProbeStatus(AddressProbeStatus.idle);
    final seqToken = ++_probeSeq;
    _debounce = Timer(widget.probeDebounce, () {
      if (!mounted || seqToken != _probeSeq) return;
      unawaited(_runProbe(normalized));
    });
  }

  Future<void> _runProbe(String normalized) async {
    final probe = widget.addressProbe;
    if (probe == null) return;
    final seq = ++_probeSeq;
    _lastProbed = normalized;
    if (mounted) {
      setState(() => _probeState = _AddressProbeState.probing);
      _notifyProbeStatus(AddressProbeStatus.probing);
    }
    bool ok;
    try {
      ok = await probe(normalized);
    } catch (_) {
      ok = false;
    }
    if (!mounted || seq != _probeSeq) return;
    setState(() {
      _probeState = ok ? _AddressProbeState.ok : _AddressProbeState.fail;
    });
    _notifyProbeStatus(ok ? AddressProbeStatus.ok : AddressProbeStatus.fail);
  }

  void _retryProbe() {
    final normalized = _normalized;
    if (normalized == null || widget.addressProbe == null) return;
    _debounce?.cancel();
    unawaited(_runProbe(normalized));
  }

  Widget _suffixSlot(Widget? child) {
    return SizedBox(
      width: 40,
      height: 40,
      child: child == null ? null : Center(child: child),
    );
  }

  Widget? _buildSuffixContent(
    KimiTokens tokens,
    AppLocalizations l10n,
    String? localError,
  ) {
    if (localError != null) {
      return Icon(Icons.error_outline, size: 20, color: tokens.danger);
    }
    if (widget.addressProbe == null) return null;
    if (_normalized == null) return null;
    switch (_probeState) {
      case _AddressProbeState.idle:
        return null;
      case _AddressProbeState.probing:
        return SizedBox(
          key: widget.statusKey,
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case _AddressProbeState.ok:
        return Tooltip(
          message: l10n.hostAddressProbeOk,
          child: Icon(
            Icons.check_circle_outline,
            size: 20,
            color: tokens.success,
          ),
        );
      case _AddressProbeState.fail:
        return IconButton(
          key: widget.statusKey,
          tooltip: l10n.hostAddressProbeFailRetry,
          onPressed: _retryProbe,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          icon: Icon(Icons.error_outline, size: 20, color: tokens.warning),
        );
    }
  }

  String? _localErrorText(String? value) {
    final rawInput = (value ?? '').trim();
    if (rawInput.isEmpty) return null;
    if (tryNormalizeGatewayAddressInput(rawInput) != null) return null;
    try {
      normalizeGatewayAddressInput(rawInput);
    } on FormatException catch (e) {
      return e.message.isNotEmpty
          ? e.message
          : L10n.current.hostAddressInvalidFormat;
    }
    return L10n.current.hostAddressInvalidFormat;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final localError = _localErrorText(widget.controller.text);
    final suffixContent = _buildSuffixContent(tokens, l10n, localError);
    final decoration = widget.decoration.copyWith(
      errorText: null,
      suffixIcon: _suffixSlot(suffixContent),
      suffixIconConstraints: const BoxConstraints.tightFor(
        width: 40,
        height: 40,
      ),
    );
    final field = widget.asFormField
        ? TextFormField(
            key: widget.fieldKey,
            focusNode: _effectiveFocusNode,
            controller: widget.controller,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: widget.textInputAction,
            onFieldSubmitted: widget.onFieldSubmitted,
            decoration: decoration,
            validator: (value) {
              final local = _localErrorText(value);
              if (local != null) return local;
              return widget.validator?.call(value);
            },
          )
        : TextField(
            key: widget.fieldKey,
            focusNode: _effectiveFocusNode,
            controller: widget.controller,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: widget.textInputAction,
            onSubmitted: widget.onFieldSubmitted,
            decoration: decoration,
          );

    final raw = widget.controller.text.trim();
    final normalized = _normalized;
    final showPreview = normalized != null && normalized != raw;
    final showFailHint =
        _probeState == _AddressProbeState.fail && normalized != null;
    final showLocalError = localError != null && !widget.asFormField;

    final Widget belowContent;
    if (showLocalError) {
      belowContent = Padding(
        key: const ValueKey('gateway-address-local-error'),
        padding: const EdgeInsets.only(top: 6, left: 16, right: 8),
        child: Text(
          localError,
          maxLines: 2,
          softWrap: true,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: tokens.fontSm,
            color: tokens.danger,
            fontFamilyFallback: kimiFontFallback,
          ),
        ),
      );
    } else if (showPreview || showFailHint) {
      belowContent = Padding(
        key: const ValueKey('gateway-address-preview-hint'),
        padding: const EdgeInsets.only(top: 6, left: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showPreview)
              Text(
                l10n.hostAddressPreview(normalized),
                key: widget.previewKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.textTertiary,
                  fontFamilyFallback: kimiMonoFontFallback,
                ),
              ),
            if (showFailHint)
              Text(
                l10n.hostAddressProbeFailRetry,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tokens.fontXs,
                  color: tokens.warning,
                  fontFamilyFallback: kimiFontFallback,
                ),
              ),
          ],
        ),
      );
    } else {
      belowContent = const SizedBox.shrink(
        key: ValueKey('address-below-empty'),
      );
    }

    // 根结构与 field 位置永远固定，绝不因预览/错误出现而在 TextField 与 Column 间切换，
    // 否则 TextField 内部 FocusNode 被销毁会导致输入「.」时焦点乱跳。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [field, belowContent],
    );
  }
}
