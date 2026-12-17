import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog/catalog_data.dart' show serviceRateSuffix;
import '../../core/localization/catalog_text.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';

class ServicePricingScreen extends ConsumerStatefulWidget {
  const ServicePricingScreen({super.key, required this.hindi});

  final bool hindi;

  @override
  ConsumerState<ServicePricingScreen> createState() =>
      _ServicePricingScreenState();
}

class _ServicePricingScreenState extends ConsumerState<ServicePricingScreen> {
  late Future<List<JsonMap>> _offers;

  String _label(String english, String hindi) => widget.hindi ? hindi : english;

  @override
  void initState() {
    super.initState();
    _offers = _load();
  }

  Future<List<JsonMap>> _load() async => asMapList(
    await ref.read(apiClientProvider).get('/provider/service-pricing'),
  );

  Future<void> _locationPolicies(JsonMap row) async {
    final rules = ref.read(apiClientProvider).get('/provider/service-pricing/${row['id']}/location-policies');
    await showDialog<void>(context: context, builder: (dialog) => AlertDialog(
      title: Text(_label('Location pricing limits','स्थान के अनुसार दर सीमा')),
      scrollable:true,
      content:FutureBuilder<dynamic>(future:rules,builder:(context,snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const CircularProgressIndicator();
        if (snapshot.hasError) return Text(errorMessage(context,snapshot.error!));
        final values = asMapList(snapshot.data);
        return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          if (values.isEmpty) Text(_label('No location policies','कोई स्थान नीति नहीं')),
          for (final rule in values) ...[
            Text('#${rule['id']} · ${rule['city_name'] ?? _label('Global','सभी क्षेत्र')}'),
            Text('${_label('Rate limits','दर सीमा')} · ${rupees(rule['minimum_rate'])} – ${rupees(rule['maximum_rate'])}'),
            if (rule['recommended_rate'] != null) Text('${_label('Recommended','सुझाई गई')} · ${rupees(rule['recommended_rate'])}'),
            Text('${rule['effective_from']} UTC'),
          ],
        ]);
      }),
      actions:[TextButton(onPressed:() => Navigator.pop(dialog),child:Text(dialog.tr('close')))],
    ));
  }

  Future<void> _history(JsonMap row) async {
    final history = ref.read(apiClientProvider).get('/provider/service-pricing/${row['id']}/exceptions');
    await showDialog<void>(context: context, builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(_label('Exception history','छूट अनुरोधों का इतिहास')),
      content: FutureBuilder<dynamic>(future: history, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Text(errorMessage(context, snapshot.error!));
        final entries = asMapList(snapshot.data);
        if (entries.isEmpty) return Text(_label('No requests','कोई अनुरोध नहीं'));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final entry in entries)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${rupees(entry['proposed_price'])} · ${context.tr('work.${entry['status']}')} · #${entry['policy_version']}'),
                if (entry['location_policy_id'] != null) Text('${_label('Location policy','स्थान नीति')} #${entry['location_policy_id']}'),
                if (toStr(entry['decision_reason']) case final String reason) Text(reason),
              ],
            )),
        ]);
      }),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(dialog.tr('close')))],
    ));
  }

  Future<void> _edit(JsonMap row) async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _OfferDialog(row: row, label: _label),
    );
    if (updated == true && mounted) setState(() => _offers = _load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_label('My services & pricing', 'मेरी सर्विस और कीमतें')),
    ),
    body: SafeArea(
      child: FutureBuilder(
        future: _offers,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(
              error: snapshot.error!,
              onRetry: () => setState(() => _offers = _load()),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return Center(
              child: Text(
                _label(
                  'No eligible services',
                  'कोई योग्य सर्विस उपलब्ध नहीं है',
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final enabled = toBool(row['enabled']);
              final bookable = toBool(row['bookable']);
              final status = !enabled
                  ? _label('Disabled', 'बंद')
                  : bookable
                  ? _label('Bookable', 'बुकिंग के लिए उपलब्ध')
                  : _label('Outside price range', 'कीमत सीमा से बाहर');
              return ListTile(
                title: Text(context.catalog(row, 'name') ?? ''),
                subtitle: Text('₹${row['price']}${serviceRateSuffix(row, context.tr('pricing.hour'), context.tr('pricing.unit'), context.tr('inspection.fee'))} · $status'),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'location') _locationPolicies(row);
                    else _history(row);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value:'location',child:Text(_label('Location pricing limits','स्थान के अनुसार दर सीमा'))),
                    PopupMenuItem(value:'history',child:Text(_label('Exception history','छूट अनुरोधों का इतिहास'))),
                  ],
                ),
                onTap: () => _edit(row),
              );
            },
          );
        },
      ),
    ),
  );
}

class _OfferDialog extends ConsumerStatefulWidget {
  const _OfferDialog({required this.row, required this.label});

  final JsonMap row;
  final String Function(String, String) label;

  @override
  ConsumerState<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends ConsumerState<_OfferDialog> {
  late final _rate = TextEditingController(
    text: widget.row['price'].toString(),
  );
  late bool _enabled = toBool(widget.row['enabled']);
  final _reason = TextEditingController();
  int? _locationPolicyId;
  Future<List<JsonMap>>? _exceptionPolicies;
  bool _saving = false;
  String? _exceptionStatus;
  String? _error;

  @override
  void dispose() {
    _rate.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save({bool exception = false}) async {
    final rate = _rate.text.trim();
    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(rate)) {
      setState(
        () => _error = widget.label(
          'Enter a valid price.',
          'सही कीमत दर्ज करें।',
        ),
      );
      return;
    }
    final reason = _reason.text.trim();
    if (exception && reason.isEmpty) {
      setState(
        () => _exceptionStatus = widget.label(
          'Enter a reason for the exception.',
          'कीमत में छूट का कारण दर्ज करें।',
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final path = '/provider/service-pricing/${widget.row['id']}';
      if (!exception) {
        await api.put(path, body: {'price': rate, 'enabled': _enabled});
        if (mounted) Navigator.pop(context, true);
        return;
      }
      final result = asMap(
        await api.post(
          '$path/exceptions',
          body: {'price': rate, 'reason': reason, 'locationPolicyId': _locationPolicyId},
        ),
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _exceptionStatus = switch (result['status']) {
          'APPROVED' => widget.label(
            'Approved. Save this rate to publish it.',
            'स्वीकृत। कीमत लागू करने के लिए सेव करें।',
          ),
          'REJECTED' => widget.label(
            'This exception was rejected.',
            'यह अनुरोध अस्वीकृत हो गया।',
          ),
          _ => widget.label('Pending review', 'समीक्षा बाकी है'),
        };
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorMessage(context, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final label = widget.label;
    return AlertDialog(
      scrollable: true,
      title: Text(context.catalog(row, 'name') ?? ''),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (row['recommended_partner_price'] != null)
            Text(
              '${label('Recommended', 'सुझाई गई कीमत')} ₹${row['recommended_partner_price']}',
            ),
          if (row['min_partner_price'] != null ||
              row['max_partner_price'] != null)
            Text(
              '${label('Permitted range', 'अनुमत सीमा')} · ${row['min_partner_price'] ?? '—'} – ${row['max_partner_price'] ?? '—'}',
            ),
          TextField(
            controller: _rate,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: label('Price (₹)', 'कीमत (₹)'),
              errorText: _error,
            ),
          ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(label('Price exception', 'कीमत सीमा में छूट')),
              onExpansionChanged: (open) {
                if (open && _exceptionPolicies == null) {
                  setState(() => _exceptionPolicies = ref.read(apiClientProvider)
                      .get('/provider/service-pricing/${widget.row['id']}/location-policies')
                      .then(asMapList));
                }
              },
              children: [
                FutureBuilder<List<JsonMap>>(future: _exceptionPolicies, builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
                  if (snapshot.hasError) return Text(errorMessage(context, snapshot.error!));
                  return DropdownButtonFormField<int>(
                    initialValue: _locationPolicyId ?? 0,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(value: 0, child: Text(label('Service-wide','पूरी सेवा'))),
                      for (final policy in snapshot.data ?? const <JsonMap>[])
                        DropdownMenuItem(value: toInt(policy['id']), child: Text('#${policy['id']} · ${policy['city_name'] ?? policy['scope']}')),
                    ],
                    onChanged: _saving ? null : (value) => setState(() => _locationPolicyId = value == 0 ? null : value),
                    decoration: InputDecoration(labelText: label('Policy scope','नीति क्षेत्र')),
                  );
                }),
                TextField(
                  controller: _reason,
                  enabled: !_saving,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: label('Reason', 'कारण'),
                  ),
                ),
                OutlinedButton(
                  onPressed: _saving ? null : () => _save(exception: true),
                  child: Text(label('Request exception', 'छूट माँगें')),
                ),
                if (_exceptionStatus != null) Text(_exceptionStatus!),
              ],
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label('Accept bookings', 'बुकिंग लें')),
            value: _enabled,
            onChanged: _saving
                ? null
                : (value) => setState(() => _enabled = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(label('Cancel', 'रद्द करें')),
        ),
        FilledButton(
          onPressed: _saving ? null : () => _save(),
          child: Text(label('Save', 'सेव करें')),
        ),
      ],
    );
  }
}
