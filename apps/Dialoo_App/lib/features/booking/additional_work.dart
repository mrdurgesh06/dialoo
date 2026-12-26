import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/json.dart';
import '../../core/media/feature_media.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/detail_parts.dart';
import 'booking_data.dart';

class AdditionalWorkButton extends ConsumerWidget {
  const AdditionalWorkButton({super.key, required this.booking, this.partner = false, this.tile = false});
  final Booking booking;
  final bool partner;
  /// Render as a compact [ActionTile] row (booking detail action group) instead of an outlined button.
  final bool tile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> open() async {
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => _AdditionalWorkPage(booking: booking, partner: partner),
      ));
      if (context.mounted) ref.invalidate(bookingDetailProvider(booking.id));
    }
    if (tile) return ActionTile(icon: Icons.receipt_long_outlined, label: context.tr('work.bill'), onTap: open);
    return OutlinedButton(onPressed: open, child: Text(context.tr('work.bill')));
  }
}

class _AdditionalWorkPage extends ConsumerStatefulWidget {
  const _AdditionalWorkPage({required this.booking, required this.partner});
  final Booking booking;
  final bool partner;

  @override
  ConsumerState<_AdditionalWorkPage> createState() => _AdditionalWorkPageState();
}

class _AdditionalWorkPageState extends ConsumerState<_AdditionalWorkPage> {
  final _form = GlobalKey<FormState>();
  final _extra = TextEditingController();
  final _travel = TextEditingController();
  String _reductionComponent = "SERVICE";
  final _discount = TextEditingController();
  late final _evidence = DraftAttachments('ADDITIONAL_WORK', bookingId:widget.booking.id);
  bool _reducing = false;
  bool _meteredRequest = false;
  String? get _type => toStr(asMap(_bill?['receipt'])['pricing_type']);
  bool get _hourly => _type == 'HOURLY';
  bool get _metered => _hourly || _type == 'UNIT_BASED';
  final _description = TextEditingController();
  final _reason = TextEditingController();
  final _lines = [_Line()];
  JsonMap? _bill;
  Object? _error;
  bool _busy = false;
  String? _key;

  String get _path => '/bookings/${widget.booking.id}/additional-work';
  bool get _inProgress => widget.booking.status == 'IN_PROGRESS';

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  @override
  void dispose() {
    _extra.dispose();
    _travel.dispose();
    _discount.dispose();
    _evidence.dispose();
    _description.dispose();
    _reason.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final bill = asMap(await ref.read(apiClientProvider).get(_path));
    if (mounted) setState(() => _bill = bill);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    await _run(() async {
      final api = ref.read(apiClientProvider);
      await _evidence.save(api, (drafts) async {
        await api.post(_path, body: {
        'drafts': drafts,
        'requestKey': _key ??= _newKey(),
        'description': _description.text.trim(),
        'reason': _reason.text.trim(),
        'items': _meteredRequest || _reducing ? [] : _lines.map((line) =>
          {...line.toJson(), if (_metered) 'kind':'MATERIAL'}).toList(),
        if (!_reducing && _meteredRequest && _hourly) 'extraMinutes': int.parse(_extra.text.trim()),
        if (!_reducing && _meteredRequest && !_hourly) 'extraQuantity': _extra.text.trim(),
        if (_reducing) 'reduction': _discount.text.trim(),
        if (_reducing) 'reductionComponent': _reductionComponent,
        if (!_reducing && _travel.text.trim().isNotEmpty) 'additionalTravel': _travel.text.trim(),
        });
      });
      if (!mounted) return;
      setState(() {
        _key = null;
        _extra.clear();
        _travel.clear();
        _discount.clear();
        _description.clear();
        _reason.clear();
        for (final line in _lines) {
          line.dispose();
        }
        _lines..clear()..add(_Line());
      });
      await _load();
    });
  }

  Future<void> _decide(int id, bool approved) => _run(() async {
    await ref.read(apiClientProvider).put('$_path/$id/decision', body: {'approved': approved});
    await _load();
  });

  String? _required(String? value) => value == null || value.trim().isEmpty ? context.tr('work.required') : null;
  String? _positive(String? value) => !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value ?? '') ||
      (num.tryParse(value ?? '') ?? 0) <= 0 ? context.tr('work.required') : null;

  Future<void> _shareReceipt(JsonMap bill, JsonMap receipt, {bool print = false}) async {
    final items = asMapList(bill['items']);
    final text = <String>[
      context.tr('work.bill'),
      if (receipt['booking_code'] != null) '${context.tr('work.reference')} · ${receipt['booking_code']}',
      for (final entry in {
        'partner_name':'work.partner', 'customer_name':'work.customer', 'service_name':'work.service',
        'recorded_payment_method':'work.paymentMethod',
      }.entries)
        if (receipt[entry.key] != null)
          '${context.tr(entry.value)} · ${entry.key == 'recorded_payment_method' ? context.tr('work.payment.${receipt[entry.key]}') : receipt[entry.key]}',
      for (final entry in {
        'inspection_fee':'inspection.fee', 'inspection_fee_credit':'inspection.credit',
        'quotation_tax':'inspection.repairTax', 'invoice_travel':'work.finalTravel', 'invoice_tax':'work.tax', 'original_travel':'work.travel', 'original_tax':'work.tax', 'original_discount':'work.discount',
      }.entries)
        if (receipt[entry.key] != null) '${context.tr(entry.value)} · ${rupees(receipt[entry.key])}',
      if (bill['originalTotal'] != null) '${context.tr('work.original')} · ${rupees(bill['originalTotal'])}',
      for (final line in asMapList(bill['approvedQuotationItems']))
        '${line['description']} · ${line['quantity']} ${line['unit_label']} × ${rupees(line['unit_price'])} = ${rupees(line['amount'])}',
      for (final revision in asMapList(bill['revisions']).where((row) => row['status'] == 'APPROVED')) ...[
        '${revision['description']} · ${rupees(revision['amount'])}',
        if (revision['additional_billable_minutes'] != null)
          '${revision['additional_billable_minutes']} ${context.tr('pricing.minutes')} · ${rupees(revision['agreed_metered_rate'])} / ${context.tr('pricing.hour')}',
        if (revision['additional_billable_units'] != null)
          '${revision['additional_billable_units']} ${revision['agreed_metered_unit']}',
        for (final line in items.where((item) => item['work_id'] == revision['id']))
          '${line['description']} · ${line['quantity']} × ${rupees(line['unit_price'])} = ${rupees(line['amount'])}',
      ],
      '${context.tr('work.payable')} · ${rupees(bill['finalAmount'] ?? bill['authorizedTotal'])}',
      if (bill['paymentStatus'] != null) context.tr(bill['paymentStatus'] == 'PAID' ? 'work.paid' : 'work.unpaid'),
      if (bill['paymentVerification'] == 'PARTNER_RECORDED') context.tr('work.recorded'),
    ].join('\n');
    await _run(() async {
      try {
        await const MethodChannel('dialoo/receipt').invokeMethod<void>(print ? 'print' : 'share', {'text':text});
      } on MissingPluginException {
        await Clipboard.setData(ClipboardData(text: text));
        if (mounted) showSnack(context, context.tr('work.receiptCopied'));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bill = _bill;
    final items = asMapList(bill?['items']);
    final receipt = asMap(bill?['receipt']);
    final completed = toUtc(receipt['completed_at'])?.toLocal();
    final moneyRows = {
      if (receipt['inspection_fee'] == null) 'original_labour': 'work.originalLabour',
      'inspection_fee': 'inspection.fee', 'inspection_fee_credit': 'inspection.credit',
      'quotation_discount': 'work.discount', 'quotation_tax': 'inspection.repairTax', 'invoice_travel':'work.finalTravel', 'invoice_tax': 'work.tax', 'original_travel': 'work.travel',
      'original_discount': 'work.discount', 'original_tax': 'work.tax',
      'invoice_labour': 'work.finalLabour', 'invoice_material': 'work.finalMaterial',
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('work.bill')), actions: [
        IconButton(tooltip: context.tr('retry'), onPressed: _busy ? null : () => _run(_load), icon: const Icon(Icons.refresh)),
      ]),
      body: SafeArea(child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(errorMessage(context, _error!)),
          if (bill != null) ...[
            for (final entry in {
              'booking_code': 'work.reference', 'partner_name': 'work.partner',
              'customer_name': 'work.customer', 'service_name': 'work.service',
            }.entries)
              if (receipt[entry.key] != null)
                Text('${context.tr(entry.value)} · ${receipt[entry.key]}'),
            if (completed != null)
              Wrap(spacing: 8, runSpacing: 4, children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.ios_share_outlined),
                  onPressed: _busy ? null : () => _shareReceipt(bill, receipt),
                  label: Text(context.tr('work.shareReceipt')),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.print_outlined),
                  onPressed: _busy ? null : () => _shareReceipt(bill, receipt, print: true),
                  label: Text(context.tr('work.printReceipt')),
                ),
              ]),
            if (completed != null)
              Text('${context.tr('work.completed')} · ${MaterialLocalizations.of(context).formatMediumDate(completed)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(completed))}'),
            if (receipt['pricing_type'] == 'FIXED_PRICE') Text(context.tr('pricing.fixed')),
            if (receipt['pricing_type'] == 'HOURLY')
              Text('${rupees(receipt['unit_rate'])} / ${context.tr('pricing.hour')} · ${receipt['billable_minutes']} ${context.tr('pricing.minutes')}'),
            if (receipt['pricing_type'] == 'UNIT_BASED')
              Text('${rupees(receipt['unit_rate'])} / ${receipt['unit_label']} × ${receipt['billable_units']}'),
            for (final entry in moneyRows.entries)
              if (receipt[entry.key] != null) Text('${context.tr(entry.value)} · ${rupees(receipt[entry.key])}'),
            if (bill['originalTotal'] != null)
              Text('${context.tr('work.original')} · ${rupees(bill['originalTotal'])}'),
            Text('${context.tr('work.payable')} · ${rupees(bill['finalAmount'] ?? bill['authorizedTotal'])}'),
            if (receipt['recorded_payment_method'] != null)
              Text('${context.tr('work.paymentMethod')} · ${context.tr('work.payment.${receipt['recorded_payment_method']}')}'),
            if (asMapList(bill['approvedQuotationItems']).isNotEmpty) Text(context.tr('inspection.APPROVED')),
            for (final line in asMapList(bill['approvedQuotationItems']))
              Text('${line['description']} · ${line['quantity']} ${line['unit_label']} × ${rupees(line['unit_price'])} = ${rupees(line['amount'])}'),
            if (bill['paymentVerification'] == 'PARTNER_RECORDED') Text(context.tr('work.recorded')),
            for (final request in asMapList(bill['revisions']))
              Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${request['description']} · ${rupees(request['amount'])}'),
                  Text('${request['reason']} · ${context.tr('work.${request['status']}')}'),
                  if (request['reduction_component'] != null)
                    Text('${context.tr('work.originalCharge')}: ${context.tr(request['reduction_component'] == 'TRAVEL' ? 'work.travel' : 'work.serviceCharge')}'),
                  if (request['additional_billable_minutes'] != null)
                    Text('${request['additional_billable_minutes']} ${context.tr('pricing.minutes')} · ${rupees(request['agreed_metered_rate'])} / ${context.tr('pricing.hour')}'),
                  if (request['additional_billable_units'] != null)
                    Text('${request['additional_billable_units']} ${request['agreed_metered_unit']} · ${rupees(request['agreed_metered_rate'])} / ${request['agreed_metered_unit']}'),
                  for (final item in items.where((item) => item['work_id'] == request['id']))
                    Text('${context.tr(item['kind'] == 'TRAVEL' ? 'work.travel' : 'work.${item['kind']}')} · ${item['description']} · ${item['quantity']} × ${rupees(item['unit_price'])} = ${rupees(item['amount'])}'),
                  if ((toDouble(request['approved_tax_delta'] ?? request['proposed_tax_delta']) ?? 0) != 0)
                    Text('${context.tr('work.taxAdjustment')} · ${rupees(request['approved_tax_delta'] ?? request['proposed_tax_delta'])}'),
                  FeatureAssetGallery(assets: request['evidence'], onRefresh: () => _run(_load)),
                  if (!widget.partner && _inProgress && request['status'] == 'PENDING')
                    Wrap(spacing: 8, children: [
                      FilledButton(onPressed: _busy ? null : () => _decide(toInt(request['id'])!, true),
                        child: Text('${context.tr('work.approve')} · ${rupees((toDouble(request['amount']) ?? 0) + (toDouble(request['proposed_tax_delta']) ?? 0))}')),
                      OutlinedButton(onPressed: _busy ? null : () => _decide(toInt(request['id'])!, false),
                        child: Text(context.tr('work.reject'))),
                    ]),
                ],
              ))),
            if (widget.partner && _inProgress && bill['originalTotal'] != null)
              Form(key: _form, child: Column(children: [
                TextFormField(controller: _description, enabled: !_busy, maxLength: 300, validator: _required,
                  decoration: InputDecoration(labelText: context.tr('work.description'))),
                TextFormField(controller: _reason, enabled: !_busy, maxLength: 300, validator: _required,
                  decoration: InputDecoration(labelText: context.tr('work.reason'))),
                SwitchListTile(value:_reducing, onChanged:_busy ? null : (value) => setState(() => _reducing=value),
                  title:Text(context.tr('work.reduction'))),
                if (_reducing)
                  DropdownButtonFormField<String>(
                    initialValue: _reductionComponent,
                    decoration: InputDecoration(labelText: context.tr('work.originalCharge')),
                    items: [
                      DropdownMenuItem(value: 'SERVICE', child: Text(context.tr('work.serviceCharge'))),
                      DropdownMenuItem(value: 'TRAVEL', enabled: (toDouble(receipt['original_travel']) ?? 0) > 0,
                        child: Text(context.tr('work.travel'))),
                    ],
                    onChanged: _busy ? null : (value) => setState(() => _reductionComponent = value!),
                  ),
                if (!_reducing && (toDouble(receipt['travel_limit']) ?? 0) > 0)
                  TextFormField(controller: _travel, enabled: !_busy,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (value) => (value ?? '').trim().isEmpty ? null : _positive(value),
                    decoration: InputDecoration(labelText: context.tr('work.extraTravel'))),
                if (_reducing)
                  TextFormField(controller:_discount, enabled:!_busy, validator:_positive,
                    keyboardType:const TextInputType.numberWithOptions(decimal:true),
                    decoration:InputDecoration(labelText:context.tr(receipt['tax_percent'] == null ? 'work.reduction' : 'work.reductionBeforeTax'))),
                if (!_reducing && _metered && (!_hourly || receipt['billing_increment_minutes'] != null))
                  SwitchListTile(value:_meteredRequest, onChanged:_busy ? null : (value) => setState(() => _meteredRequest=value),
                    title:Text(context.tr(_hourly ? 'work.extraMinutes' : 'work.extraQuantity'))),
                if (!_reducing && _meteredRequest)
                  TextFormField(controller:_extra, enabled:!_busy,
                    keyboardType:TextInputType.numberWithOptions(decimal:!_hourly),
                    validator:(value) => _hourly && int.tryParse(value?.trim() ?? '') == null
                      ? context.tr('work.required') : _positive(value),
                    decoration:InputDecoration(labelText:context.tr(_hourly ? 'work.extraMinutes' : 'work.extraQuantity'))),
                if (!_reducing && !_meteredRequest) for (final line in _lines)
                  Card(key: ObjectKey(line), child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
                    if (!_metered) DropdownButtonFormField<String>(
                      initialValue: line.kind,
                      items: [for (final type in ['LABOUR', 'MATERIAL'])
                        DropdownMenuItem(value: type, child: Text(context.tr('work.$type')))],
                      onChanged: _busy ? null : (value) => setState(() => line.kind = value!),
                    ),
                    TextFormField(controller: line.description, enabled: !_busy, maxLength: 150,
                      validator: _required, decoration: InputDecoration(labelText: context.tr('work.item'))),
                    TextFormField(controller: line.quantity, enabled: !_busy, validator: _positive,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: context.tr('work.quantity'))),
                    TextFormField(controller: line.unitPrice, enabled: !_busy, validator: _positive,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: context.tr('work.unitPrice'))),
                  ]))),
                DraftPicker(drafts:_evidence, disabled:_busy),
                Wrap(spacing: 8, children: [
                  OutlinedButton(onPressed: _busy || _reducing || _meteredRequest || _lines.length >= 20 ? null : () => setState(() => _lines.add(_Line())),
                    child: Text(context.tr('work.add'))),
                  if (!_reducing && !_meteredRequest && (_lines.length > 1 || (_lines.isNotEmpty && (toDouble(receipt['travel_limit']) ?? 0) > 0))) OutlinedButton(onPressed: _busy ? null : () => setState(() => _lines.removeLast().dispose()),
                    child: Text(context.tr('work.remove'))),
                  FilledButton(onPressed: _busy ? null : _submit, child: Text(context.tr('work.request'))),
                ]),
              ])),
          ],
        ],
      )),
    );
  }
}

class _Line {
  String kind = 'LABOUR';
  final description = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final unitPrice = TextEditingController();

  Map<String, String> toJson() => {'kind': kind, 'description': description.text.trim(),
    'quantity': quantity.text.trim(), 'unitPrice': unitPrice.text.trim()};

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
  }
}

String _newKey() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
}
