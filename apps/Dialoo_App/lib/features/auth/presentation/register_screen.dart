import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';
import '../domain/app_user.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.role});
  final String? role;
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _terms = false;
  bool _busy = false;
  bool _show = false;

  Actor get _actor => (widget.role ?? '').toLowerCase().startsWith('p')
      ? Actor.provider
      : Actor.customer;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _v(String? Function(String?) f, String? v) {
    final k = f(v);
    return k == null ? null : context.tr(k);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_terms) {
      showSnack(context, context.tr('login.terms.required'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await ref.read(authRepositoryProvider).register(
            fullName: _name.text,
            mobile: _mobile.text,
            password: _password.text,
            email: _email.text,
            actor: _actor,
            acceptedTerms: true,
          );
      await ref.read(sessionProvider.notifier).completeLogin(r);
      if (mounted && context.canPop()) context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.tr('reg.title'))),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(24),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                      radius: 29,
                      backgroundColor: Color(0xFFEAF1FF),
                      child: Icon(Icons.person_add_alt_1_rounded,
                          color: Color(0xFF1554D1))),
                ),
                const SizedBox(height: 18),
                TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration:
                        InputDecoration(labelText: context.tr('reg.name')),
                    validator: (v) => _v(Validators.name, v)),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _mobile,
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
                const SizedBox(height: 14),
                TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration:
                        InputDecoration(labelText: context.tr('reg.email')),
                    validator: (v) => _v(Validators.optionalEmail, v)),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _password,
                  obscureText: !_show,
                  decoration: InputDecoration(
                    labelText: context.tr('reg.password'),
                    suffixIcon: IconButton(
                        icon: Icon(
                            _show ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _show = !_show)),
                  ),
                  validator: (v) => _v(Validators.password, v),
                ),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Checkbox(
                      value: _terms,
                      onChanged: (v) => setState(() => _terms = v ?? false)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: GestureDetector(
                        onTap: () => context.push('/terms'),
                        child: Text(context.tr('login.terms.accept'),
                            style: const TextStyle(
                                fontSize: 13, color: Brand.muted)),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                BusyButton(
                    label: context.tr('reg.create'),
                    busy: _busy,
                    onPressed: _submit),
              ],
            ),
          ),
        ),
      );
}
