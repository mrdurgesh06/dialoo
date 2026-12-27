import 'dart:developer' as developer;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/providers.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';
import '../data/otp_gateway.dart';
import '../domain/app_user.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.role});
  final String? role;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  /// MSG91 SDK errors are third-party English text: Hindi users get the app's own wording instead.
  String _otpFailure(OtpWidgetException e, String key) =>
      Localizations.localeOf(context).languageCode == 'hi' ? context.tr(key) : e.message;

  final _otpKey = GlobalKey<FormState>();
  final _pwKey = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  final _otp = TextEditingController();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  late final TabController _tabs = TabController(length: 2, vsync: this);

  late Actor _actor;
  bool _terms = false;
  bool _termsError = false;
  bool _busy = false;
  bool _otpSent = false;
  bool _showPw = false;
  OtpConfig? _cfg;
  int _cooldown = 0;
  Timer? _timer;
  String? _devHint;

  @override
  void initState() {
    super.initState();
    final saved = ref.read(sharedPrefsProvider).getString(PrefsKeys.role);
    final r = (widget.role ?? saved ?? 'customer').toLowerCase();
    _actor =
        r == 'provider' || r == 'partner' ? Actor.provider : Actor.customer;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tabs.dispose();
    _mobile.dispose();
    _otp.dispose();
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown = (_cooldown - 1).clamp(0, 9999));
      if (_cooldown == 0) t.cancel();
    });
  }

  bool _checkTerms() {
    setState(() => _termsError = !_terms);
    if (!_terms) {
      showSnack(context, context.tr('login.terms.required'), error: true);
    }
    return _terms;
  }

  Future<void> _sendOtp({bool resend = false}) async {
    if (_busy) return;
    if (!_otpKey.currentState!.validate() || !_checkTerms()) return;
    final timing = developer.TimelineTask()..start('Dialoo OTP submission flow');
    setState(() => _busy = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      if (!resend || _cfg == null) _cfg = await repo.otpConfig();
      final mobile = Validators.normalizeMobile(_mobile.text);
      if (_cfg!.widgetMode) {
        final gw = ref.read(otpWidgetGatewayProvider);
        if (resend) {
          await gw.resend();
        } else {
          await gw.send(_cfg!, mobile);
        }
        _startCooldown(30);
      } else {
        final issued = await repo.requestOtp(mobile);
        _startCooldown(issued.resendInSeconds);
        if (!AppConfig.isProduction && issued.devOtp != null) {
          _devHint = 'DEV OTP: ${issued.devOtp}';
        }
      }
      if (mounted) setState(() => _otpSent = true);
    } on OtpWidgetException catch (e) {
      if (mounted) showSnack(context, _otpFailure(e, 'err.otp'), error: true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      timing.finish();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_busy) return;
    if (!_otpKey.currentState!.validate() || !_checkTerms()) return;
    final timing = developer.TimelineTask()..start('Dialoo OTP verification flow');
    setState(() => _busy = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final cfg = _cfg ?? await repo.otpConfig();
      final AuthResult r;
      if (cfg.widgetMode) {
        final token =
            await ref.read(otpWidgetGatewayProvider).verify(_otp.text.trim());
        r = await repo.widgetVerify(
            accessToken: token, actor: _actor, acceptedTerms: true);
      } else {
        r = await repo.verifyOtp(
            mobile: _mobile.text,
            otp: _otp.text,
            actor: _actor,
            acceptedTerms: true);
      }
      await ref.read(sessionProvider.notifier).completeLogin(r);
      // Router redirect takes the user to the right side.
    } on OtpWidgetException catch (e) {
      if (mounted) showSnack(context, _otpFailure(e, 'err.otpVerify'), error: true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      timing.finish();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _passwordLogin() async {
    if (!_pwKey.currentState!.validate() || !_checkTerms()) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(authRepositoryProvider).login(
          identifier: _identifier.text,
          password: _password.text,
          actor: _actor,
          acceptedTerms: true);
      await ref.read(sessionProvider.notifier).completeLogin(r);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _v(String? Function(String?) f, String? value) {
    final k = f(value);
    return k == null ? null : context.tr(k);
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(apiClientProvider);
    final partner = _actor == Actor.provider;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(children: [
          ServerWakeBanner(listenable: api.wake),
          Expanded(
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Image.asset('assets/images/dialoo-logo-wide.webp',
                        width: 134,
                        height: 44,
                        fit: BoxFit.contain,
                        semanticLabel: 'Dialoo'),
                  ),
                  const SizedBox(height: 20),
                  Text(context.tr('login.title'),
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                        color: partner ? Brand.orangeSoft : Brand.blueSoft,
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Icon(
                          partner
                              ? Icons.handyman_rounded
                              : Icons.person_rounded,
                          size: 18,
                          color: partner ? Brand.orange : Brand.blue),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              context.tr(partner
                                  ? 'login.asPartner'
                                  : 'login.asCustomer'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13))),
                      TextButton(
                        style: TextButton.styleFrom(
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 8)),
                        onPressed: _busy
                            ? null
                            : () => setState(() => _actor =
                                partner ? Actor.customer : Actor.provider),
                        child: Text(context.tr('login.switch')),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    decoration: BoxDecoration(
                        color: const Color(0xFFEAEFF7),
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.all(4),
                    child: TabBar(
                      controller: _tabs,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: const [
                            BoxShadow(color: Color(0x14101828), blurRadius: 6)
                          ]),
                      labelColor: Brand.blue,
                      unselectedLabelColor: Brand.muted,
                      labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                      tabs: [
                        for (final key in ['login.otp', 'login.password'])
                          Tab(
                              height: 24 +
                                  MediaQuery.textScalerOf(context).scale(23),
                              child: Text(context.tr(key),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis))
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  AnimatedBuilder(
                    animation: _tabs,
                    builder: (_, __) =>
                        _tabs.index == 0 ? _otpForm() : _passwordForm(),
                  ),
                  const SizedBox(height: 14),
                  _termsRow(),
                  const SizedBox(height: 18),
                  if (_tabs.index == 0) ...[
                    BusyButton(
                      label: context
                          .tr(_otpSent ? 'login.verify' : 'login.sendOtp'),
                      busy: _busy,
                      onPressed: _otpSent ? _verifyOtp : _sendOtp,
                    ),
                  ] else
                    BusyButton(
                        label: context.tr('login.signIn'),
                        busy: _busy,
                        onPressed: _passwordLogin),
                  const SizedBox(height: 8),
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        TextButton(
                            onPressed: () => context.push(
                                '/register?role=${actorWire(_actor).toLowerCase()}'),
                            child: Text(context.tr('login.register'))),
                        TextButton(
                            onPressed: () => context.push('/forgot'),
                            child: Text(context.tr('login.forgot'))),
                      ]),
                  if (!partner)
                    Center(
                        child: TextButton(
                            onPressed: () => context.go('/c/home'),
                            child: Text(context.tr('guest')))),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _otpForm() => Form(
        key: _otpKey,
        child: Column(children: [
          TextFormField(
            controller: _mobile,
            enabled: !_otpSent,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(13)
            ],
            autofillHints: const [AutofillHints.telephoneNumberNational],
            decoration: InputDecoration(
                labelText: context.tr('login.mobile'),
                hintText: context.tr('login.mobile.hint'),
                prefixText: '+91  ',
                counterText: ''),
            validator: (v) => _v(Validators.mobile, v),
          ),
          if (_otpSent) ...[
            const SizedBox(height: 14),
            TextFormField(
              controller: _otp,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6)
              ],
              decoration: InputDecoration(
                  labelText: context.tr('login.otp.label'), counterText: ''),
              validator: (v) => _v(Validators.otp, v),
            ),
            if (_devHint != null)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_devHint!,
                      style: const TextStyle(
                          color: Brand.orange, fontWeight: FontWeight.w700))),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: (_cooldown > 0 || _busy)
                    ? null
                    : () => _sendOtp(resend: true),
                child: Text(_cooldown > 0
                    ? '${context.tr('login.resendIn')} ${_cooldown}s'
                    : context.tr('login.resend')),
              ),
            ),
          ],
        ]),
      );

  Widget _passwordForm() => Form(
        key: _pwKey,
        child: Column(children: [
          TextFormField(
            controller: _identifier,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            decoration:
                InputDecoration(labelText: context.tr('login.identifier')),
            validator: (v) => _v(Validators.identifier, v),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: !_showPw,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: context.tr('login.password.label'),
              suffixIcon: IconButton(
                  icon: Icon(_showPw ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _showPw = !_showPw)),
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? context.tr('v.required') : null,
          ),
        ]),
      );

  Widget _termsRow() =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Checkbox(
          value: _terms,
          isError: _termsError,
          onChanged: (v) => setState(() {
            _terms = v ?? false;
            _termsError = false;
          }),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: GestureDetector(
              onTap: () => context.push('/terms'),
              child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${context.tr('login.terms.accept')}  '),
                    TextSpan(
                        text: context.tr('login.terms.view'),
                        style: const TextStyle(
                            color: Brand.blue,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline)),
                  ]),
                  style: const TextStyle(fontSize: 13, color: Brand.muted)),
            ),
          ),
        ),
      ]);
}
