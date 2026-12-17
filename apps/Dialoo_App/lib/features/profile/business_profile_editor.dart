import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../partner/partner_data.dart';

class BusinessProfileEditor extends ConsumerStatefulWidget {
  const BusinessProfileEditor({super.key, required this.profile});
  final PartnerProfile profile;

  @override
  ConsumerState<BusinessProfileEditor> createState() =>
      _BusinessProfileEditorState();
}

class _BusinessProfileEditorState extends ConsumerState<BusinessProfileEditor> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.profile.raw;
    _fields = {
      for (final (key, field) in [
        ('businessName', 'business_name'),
        ('description', 'description'),
        ('address', 'address'),
        ('yearsExperience', 'years_experience'),
        ('serviceRadiusKm', 'service_radius_km'),
        ('businessHours', 'business_hours'),
      ])
        key: TextEditingController(text: raw[field]?.toString() ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final data = <String, Object?>{
      for (final field in _fields.entries) field.key: field.value.text.trim(),
    };
    data['yearsExperience'] = int.parse(data['yearsExperience'] as String);
    data['serviceRadiusKm'] = double.parse(data['serviceRadiusKm'] as String);
    try {
      await ref.read(apiClientProvider).patch('/provider/me', body: data);
      if (!mounted) return;
      ref.invalidate(partnerProfileProvider);
      Navigator.of(context).pop();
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
          18,
          18,
          18,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: [
          for (final (key, label, max) in [
            ('businessName', 'prof.businessName', 160),
            ('description', 'prof.businessDescription', 1000),
            ('address', 'prof.businessAddress', 500),
            ('yearsExperience', 'prof.businessExperience', 2),
            ('serviceRadiusKm', 'prof.businessRadius', 6),
            ('businessHours', 'prof.businessHours', 300),
          ])
            TextFormField(
              controller: _fields[key],
              maxLength: max,
              enabled: !_busy,
              decoration: InputDecoration(labelText: context.tr(label)),
              validator: (value) {
                final input = value?.trim() ?? '';
                final years = int.tryParse(input);
                final radius = double.tryParse(input);
                final valid = switch (key) {
                  'businessName' => input.length >= 2,
                  'yearsExperience' =>
                    years != null && years >= 0 && years <= 80,
                  'serviceRadiusKm' =>
                    radius != null && radius >= 0.5 && radius <= 100,
                  _ => true,
                };
                return valid ? null : context.tr('prof.businessInvalid');
              },
            ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(context.tr('save')),
          ),
        ],
      ),
    ),
  );
}
