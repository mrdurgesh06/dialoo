import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';

/// POST /auth/password/forgot/request -> POST /auth/password/forgot/reset (OTP is sent by the backend's SMS provider).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  final _otp = TextEditingController();
  final _pw = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  int _cooldown = 0;
  Timer? _timer;
  String? _dev;

  @override
  void dispose() {
    _timer?.cancel();
    _mobile.dispose();
    _otp.dispose();
    _pw.dispose();
    super.dispose();
  }

  void _tick(int s) {
    _timer?.cancel();
    setState(() => _cooldown = s);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown = (_cooldown - 1).clamp(0, 9999));
      if (_cooldown == 0) t.cancel();
    });
  }

  String? _v(String? Function(String?) f, String? v) {
    final k = f(v);
    return k == null ? null : context.tr(k);
  }

  Future<void> _request() async {
    if (_mobile.text.isEmpty || Validators.mobile(_mobile.text) != null) {
      _form.currentState!.validate();
      return;
    }
    setState(() => _busy = true);
    try {
      final issued =
          await ref.read(authRepositoryProvider).forgotRequest(_mobile.text);
      _tick(issued.resendInSeconds);
      if (!AppConfig.isProduction && issued.devOtp != null) {
        _dev = 'DEV OTP: ${issued.devOtp}';
      }
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).forgotReset(
          mobile: _mobile.text, otp: _otp.text, newPassword: _pw.text);
      if (!mounted) return;
      showSnack(context, context.tr('forgot.done'));
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.tr('forgot.title'))),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
                padding: const EdgeInsets.all(24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: CircleAvatar(
                        radius: 29,
                        backgroundColor: Color(0xFFEAF1FF),
                        child: Icon(Icons.lock_reset_rounded,
                            color: Color(0xFF1554D1))),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _mobile,
                    enabled: !_sent,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(13)
                    ],
                    decoration: InputDecoration(
                        labelText: context.tr('login.mobile'),
                        prefixText: '+91  '),
                    validator: (v) => _v(Validators.mobile, v),
                  ),
                  if (_sent) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _otp,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6)
                      ],
                      decoration: InputDecoration(
                          labelText: context.tr('login.otp.label')),
                      validator: (v) => _v(Validators.otp, v),
                    ),
                    if (_dev != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(_dev!)),
                    const SizedBox(height: 14),
                    TextFormField(
                        controller: _pw,
                        obscureText: true,
                        decoration: InputDecoration(
                            labelText: context.tr('forgot.newPassword')),
                        validator: (v) => _v(Validators.password, v)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                          onPressed: (_cooldown > 0 || _busy) ? null : _request,
                          child: Text(_cooldown > 0
                              ? '${context.tr('login.resendIn')} ${_cooldown}s'
                              : context.tr('login.resend'))),
                    ),
                  ],
                  const SizedBox(height: 16),
                  BusyButton(
                      label: context
                          .tr(_sent ? 'forgot.reset' : 'forgot.sendCode'),
                      busy: _busy,
                      onPressed: _sent ? _reset : _request),
                ]),
          ),
        ),
      );
}
