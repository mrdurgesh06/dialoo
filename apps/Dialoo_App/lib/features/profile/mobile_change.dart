import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';

class MobileChangeSheet extends ConsumerStatefulWidget {
  const MobileChangeSheet({super.key});
  @override
  ConsumerState<MobileChangeSheet> createState() => _MobileChangeSheetState();
}

class _MobileChangeSheetState extends ConsumerState<MobileChangeSheet> {
  final _mobile = TextEditingController();
  final _oldCode = TextEditingController();
  final _newCode = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _challenge;
  bool _busy = false;

  @override
  void dispose() {
    _mobile.dispose();
    _oldCode.dispose();
    _newCode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      final challenge = _challenge;
      if (challenge == null) {
        final response = asMap(
          await api.post(
            '/profile/mobile-change/request',
            body: {'mobile': _mobile.text.trim()},
          ),
        );
        if (mounted) setState(() => _challenge = toStr(response['id']));
      } else {
        await api.post(
          '/profile/mobile-change/verify',
          body: {
            'challenge': challenge,
            'currentCode': _oldCode.text,
            'newCode': _newCode.text,
          },
        );
        if (mounted) Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Form(
      key: _form,
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: [
          TextFormField(
            controller: _mobile,
            keyboardType: TextInputType.phone,
            enabled: !_busy && _challenge == null,
            maxLength: 24,
            decoration: InputDecoration(labelText: context.tr('mobile.new')),
            validator: (value) => (value?.trim().length ?? 0) < 10
                ? context.tr('complaint.required')
                : null,
          ),
          if (_challenge != null) ...[
            for (final (controller, label) in [
              (_oldCode, 'mobile.oldCode'),
              (_newCode, 'mobile.newCode'),
            ])
              TextFormField(
                controller: controller,
                keyboardType: TextInputType.number,
                enabled: !_busy,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: context.tr(label)),
                validator: (value) => value?.length != 6
                    ? context.tr('complaint.required')
                    : null,
              ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _challenge = null;
                      _oldCode.clear();
                      _newCode.clear();
                    }),
              child: Text(context.tr('mobile.restart')),
            ),
          ],
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(
              context.tr(_challenge == null ? 'mobile.send' : 'mobile.verify'),
            ),
          ),
        ],
      ),
    ),
  );
}
