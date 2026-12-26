import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/json.dart';
import '../../core/media/feature_media.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/detail_parts.dart';
import 'booking_data.dart';

class InspectionQuotationsButton extends ConsumerWidget {
  const InspectionQuotationsButton({super.key, required this.booking, this.partner = false, this.primary = false, this.tile = false});
  final Booking booking;
  final bool partner, primary, tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (booking.raw['snapshot_pricing_type'] != 'INSPECTION_QUOTE') return const SizedBox.shrink();
    Future<void> open() async {
        await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => _Quotes(booking: booking, partner: partner),
        ));
        if (context.mounted) ref.invalidate(bookingDetailProvider(booking.id));
    }
    if (tile && !primary) return ActionTile(icon: Icons.request_quote_outlined, label: context.tr('inspection.title'), onTap: open);
    final label = Text(context.tr('inspection.title'));
    return primary ? FilledButton(onPressed: open, child: label) : OutlinedButton(onPressed: open, child: label);
  }
}

class _Quotes extends ConsumerStatefulWidget {
  const _Quotes({required this.booking, required this.partner});
  final Booking booking;
  final bool partner;

  @override
  ConsumerState<_Quotes> createState() => _QuotesState();
}

class _QuotesState extends ConsumerState<_Quotes> {
  late final _evidence = DraftAttachments('QUOTATION', bookingId:widget.booking.id);
  JsonMap? _data;
  Object? _error;
  bool _busy = false;
  String get _path => '/bookings/${widget.booking.id}/inspection-quotations';

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  @override
  void dispose() {
    _evidence.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = asMap(await ref.read(apiClientProvider).get(_path));
    if (mounted) setState(() => _data = result);
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _action(JsonMap quote, String action) => _run(() async {
    await ref.read(apiClientProvider).put('$_path/${quote['id']}/action', body: {'action': action});
    if (mounted) await _load();
  });

  Future<void> _draft() async {
    final draft = await Navigator.of(context).push<JsonMap>(MaterialPageRoute(builder: (_) => const _DraftForm()));
    if (draft == null || !mounted) return;
    await _run(() async {
      final api = ref.read(apiClientProvider);
      await _evidence.save(api, (ids) async {
        await api.post(_path,body:{...draft,'drafts':ids});
      });
      if (mounted) await _load();
    });
  }

  Future<void> _finishInspection() async {
    final code = await showDialog<String>(context: context, builder: (_) => const _CodeDialog());
    if (code == null || !mounted) return;
    await _run(() async {
      await ref.read(bookingRepositoryProvider).setStatus(widget.booking.id, 'COMPLETED', startCode: code);
      if (mounted) await _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final quotes = asMapList(data?['quotations']);
    final items = asMapList(data?['items']);
    final editable = data?['bookingStatus'] == 'ON_THE_WAY' && !quotes.any((q) => q['status'] == 'APPROVED');
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('inspection.title')), actions: [
        IconButton(onPressed: _busy ? null : () => _run(_load), icon: const Icon(Icons.refresh)),
      ]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) Text(errorMessage(context, _error!)),
        if (data != null) ...[
          Text('${context.tr('inspection.fee')} · ${rupees(data['fee'])}'),
          Text(context.tr(data['feePolicy'] == 'CREDIT_ON_APPROVAL' ? 'inspection.creditPolicy' : 'inspection.separate')),
        ],
        for (final quote in quotes)
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("#${quote['revision']} · ${context.tr('inspection.${quote['status']}')}"),
              Text(toStr(quote['description']) ?? ''),
              for (final item in items.where((item) => item['quotation_id'] == quote['id']))
                Text("${item['description']} · ${item['quantity']} ${item['unit_label']} × ${rupees(item['unit_price'])}"),
              if (quote['duration_minutes'] != null) Text('${context.tr('inspection.duration')} · ${quote['duration_minutes']}'),
              if (toUtc(quote['expires_at'])?.toLocal() case final expiry?)
                Text('${context.tr('inspection.validUntil')} · ${MaterialLocalizations.of(context).formatShortDate(expiry)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(expiry))}'),
              Text('${context.tr('work.LABOUR')} ${rupees(quote['labour'])} · ${context.tr('work.MATERIAL')} ${rupees(quote['materials'])}'),
              Text('${context.tr('work.discount')} ${rupees(quote['discount'])} · ${context.tr('inspection.credit')} ${rupees(quote['fee_credit'])}'),
              if ((toDouble(quote['repair_tax']) ?? 0) > 0)
                Text('${context.tr('inspection.repairTax')} · ${rupees(quote['repair_tax'])}'),
              Text('${context.tr('work.payable')} · ${rupees(quote['payable'])}', style: Theme.of(context).textTheme.titleMedium),
              FeatureAssetGallery(assets:quote['evidence'], onRefresh: () => _run(_load)),
              if (editable)
                Wrap(spacing: 8, children: [
                  if (widget.partner && quote['status'] == 'DRAFT')
                    FilledButton(onPressed: _busy ? null : () => _action(quote, 'SUBMIT'), child: Text(context.tr('inspection.submit'))),
                  if (widget.partner && ['DRAFT','SUBMITTED'].contains(quote['status']))
                    OutlinedButton(onPressed: _busy ? null : () => _action(quote, 'WITHDRAW'), child: Text(context.tr('inspection.withdraw'))),
                  if (!widget.partner && quote['status'] == 'SUBMITTED') ...[
                    FilledButton(onPressed: _busy ? null : () => _action(quote, 'APPROVE'),
                      child: Text('${context.tr('work.approve')} · ${rupees(quote['payable'])}')),
                    OutlinedButton(onPressed: _busy ? null : () => _action(quote, 'REJECT'), child: Text(context.tr('work.reject'))),
                  ],
                ]),
            ],
          ))),
        if (editable && widget.partner) ...[
          if (quotes.where((q) => q['submitted_at'] != null).firstOrNull?['status'] == 'REJECTED')
            FilledButton(onPressed: _busy ? null : _finishInspection, child: Text(context.tr('inspection.finish'))),
          DraftPicker(drafts:_evidence, disabled:_busy),
          OutlinedButton(onPressed: _busy ? null : _draft, child: Text(context.tr('inspection.newDraft'))),
        ],
      ])),
    );
  }
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog();
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  String _code = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('inspection.code')),
    content: TextField(keyboardType: TextInputType.number, maxLength: 4, onChanged: (value) => setState(() => _code = value)),
    actions: [FilledButton(
      onPressed: RegExp(r'^\d{4}$').hasMatch(_code) ? () => Navigator.pop(context, _code) : null,
      child: Text(context.tr('inspection.finish')),
    )],
  );
}

class _DraftForm extends StatefulWidget {
  const _DraftForm();
  @override
  State<_DraftForm> createState() => _DraftFormState();
}

class _DraftFormState extends State<_DraftForm> {
  final _form = GlobalKey<FormState>();
  final _header = <String, String>{'validityHours': '24'};
  final _lines = <Map<String, String>>[{'kind':'LABOUR','quantity':'1'}];

  Widget _field(Map<String, String> values, String name, String label, int length, {bool required = true, bool numeric = false}) =>
    TextFormField(
      initialValue: values[name],
      maxLength: length,
      keyboardType: numeric ? const TextInputType.numberWithOptions(decimal:true) : null,
      decoration: InputDecoration(labelText: context.tr(label)),
      validator: (value) {
        final trimmed = value?.trim() ?? '';
        if ((required && trimmed.isEmpty) || (numeric && trimmed.isNotEmpty && num.tryParse(trimmed) == null)) {
          return context.tr('work.required');
        }
        return null;
      },
      onSaved: (value) => values[name] = value?.trim() ?? '',
    );

  void _save() {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    Navigator.pop(context, <String,dynamic>{
      'description': _header['description'],
      'durationMinutes': _header['durationMinutes'] == '' ? null : _header['durationMinutes'],
      'validityHours': _header['validityHours'],
      'discount': _header['discount'] == '' ? null : _header['discount'],
      'items': [for (final line in _lines) {
        'unit':line['unit'], 'item': {for (final entry in line.entries) if (entry.key != 'unit') entry.key:entry.value},
      }],
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('inspection.newDraft'))),
    body: SafeArea(child: Form(key: _form, child: ListView(padding: const EdgeInsets.all(16), children: [
      _field(_header,'description','inspection.description',500),
      _field(_header,'durationMinutes','inspection.duration',5,required:false,numeric:true),
      _field(_header,'validityHours','inspection.validHours',3,numeric:true),
      _field(_header,'discount','work.discount',11,required:false,numeric:true),
      for (final line in _lines)
        Card(key: ObjectKey(line),child: Padding(padding: const EdgeInsets.all(12),child: Column(children: [
          DropdownButtonFormField<String>(
            initialValue: line['kind'],
            items: [for (final kind in ['LABOUR','MATERIAL']) DropdownMenuItem(value:kind,child:Text(context.tr('work.$kind')))],
            onChanged: (value) => line['kind'] = value!,
          ),
          _field(line,'description','work.item',150),
          _field(line,'unit','pricing.unit',40),
          _field(line,'quantity','work.quantity',9,numeric:true),
          _field(line,'unitPrice','work.unitPrice',11,numeric:true),
        ]))),
      Wrap(spacing:8,children:[
        OutlinedButton(onPressed:_lines.length >= 20 ? null : () => setState(() => _lines.add({'kind':'LABOUR','quantity':'1'})),child:Text(context.tr('work.add'))),
        if (_lines.length > 1) OutlinedButton(onPressed:() => setState(() => _lines.removeLast()),child:Text(context.tr('work.remove'))),
        FilledButton(onPressed:_save,child:Text(context.tr('inspection.saveDraft'))),
      ]),
    ]))),
  );
}
