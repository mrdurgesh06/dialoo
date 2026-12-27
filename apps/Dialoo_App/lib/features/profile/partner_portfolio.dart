import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/catalog_text.dart';
import '../../core/media/feature_media.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../catalog/catalog_data.dart';

final _publicPortfolio = FutureProvider.autoDispose.family<List<JsonMap>, int>(
  (ref, id) async => asMapList(
    await ref
        .read(apiClientProvider)
        .get('/providers/$id/portfolio', auth: false),
  ),
);
final _myPortfolio = FutureProvider.autoDispose<List<JsonMap>>(
  (ref) async =>
      asMapList(await ref.read(apiClientProvider).get('/provider/portfolio')),
);

class PublicPortfolio extends ConsumerWidget {
  const PublicPortfolio({
    super.key,
    required this.partnerId,
    required this.canBook,
  });
  final int partnerId;
  final bool canBook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(_publicPortfolio(partnerId)).valueOrNull ?? [];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('portfolio.title'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final row in rows) _PortfolioCard(row: row, onRefresh: () => ref.refresh(_publicPortfolio(partnerId).future)),
        if (canBook)
          OutlinedButton(
            onPressed: () => context.push('/c/checkout/$partnerId'),
            child: Text(context.tr('prov.book')),
          ),
      ],
    );
  }
}

class PartnerPortfolio extends ConsumerWidget {
  const PartnerPortfolio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(_myPortfolio);
    Future<void> edit(JsonMap? row) async {
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _PortfolioEditor(row: row),
      );
      if (saved == true && context.mounted) ref.invalidate(_myPortfolio);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('portfolio.title'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        OutlinedButton(
          onPressed: () => edit(null),
          child: Text(context.tr('portfolio.add')),
        ),
        rows.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => TextButton(
            onPressed: () => ref.invalidate(_myPortfolio),
            child: Text(context.tr('retry')),
          ),
          data: (items) => Column(
            children: [
              for (final row in items)
                _PortfolioCard(
                  row: row,
                  onRefresh: () => ref.refresh(_myPortfolio.future),
                  actions: [
                    TextButton(
                      onPressed: () => edit(row),
                      child: Text(context.tr('prof.edit')),
                    ),
                    TextButton(
                      onPressed: () async {
                        if (!await confirmDialog(
                              context,
                              title: context.tr('portfolio.delete'),
                            ) ||
                            !context.mounted) {
                          return;
                        }
                        try {
                          await ref
                              .read(apiClientProvider)
                              .delete('/provider/portfolio/${row['id']}');
                          if (context.mounted) ref.invalidate(_myPortfolio);
                        } catch (error) {
                          if (context.mounted) showError(context, error);
                        }
                      },
                      child: Text(context.tr('portfolio.delete')),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PortfolioCard extends StatelessWidget {
  const _PortfolioCard({required this.row, this.actions = const [], this.onRefresh});
  final JsonMap row;
  final List<Widget> actions;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            toStr(row['title']) ?? '',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            [
              context.catalog(row, 'category'),
              toStr(row['completed_on']),
            ].whereType<String>().join(' · '),
          ),
          if (row['moderation'] != null)
            Text(context.tr('portfolio.${row['moderation']}')),
          Text(toStr(row['description']) ?? ''),
          FeatureAssetGallery(assets: row['media'], onRefresh: onRefresh),
          if (actions.isNotEmpty) Wrap(children: actions),
        ],
      ),
    ),
  );
}

class _PortfolioEditor extends ConsumerStatefulWidget {
  const _PortfolioEditor({required this.row});
  final JsonMap? row;
  @override
  ConsumerState<_PortfolioEditor> createState() => _PortfolioEditorState();
}

class _PortfolioEditorState extends ConsumerState<_PortfolioEditor> {
  final _drafts = DraftAttachments('PORTFOLIO');
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: toStr(widget.row?['title']));
  late final _description = TextEditingController(
    text: toStr(widget.row?['description']),
  );
  late final _order = TextEditingController(
    text: toStr(widget.row?['display_order']) ?? '100',
  );
  late DateTime? _day = DateTime.tryParse(
    toStr(widget.row?['completed_on']) ?? '',
  );
  late int? _category = toInt(widget.row?['category_id']);
  late bool _visible = toBool(widget.row?['visible']);
  bool _replace = false;
  bool _busy = false;

  @override
  void dispose() {
    _drafts.dispose();
    _title.dispose();
    _description.dispose();
    _order.dispose();
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? context.tr('complaint.required')
      : null;
  String _date(DateTime date) => date.toIso8601String().split('T').first;
  Future<void> _save() async {
    if (_busy ||
        !_form.currentState!.validate() ||
        _day == null ||
        _category == null) {
      return;
    }
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    try {
      await _drafts.save(api, (drafts) async {
        final body = {
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          'categoryId': _category,
          'completedOn': _date(_day!),
          'displayOrder': int.parse(_order.text.trim()),
          'visible': _visible,
          'replaceMedia': _replace,
          'drafts': drafts,
        };
        final id = toInt(widget.row?['id']);
        if (id == null) {
          await api.post('/provider/portfolio', body: body);
        } else {
          await api.put(
            '/provider/portfolio/$id',
            body: body,
            idempotent: false,
          );
        }
        if (mounted) Navigator.pop(context, true);
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? [];
    return SafeArea(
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
              controller: _title,
              maxLength: 160,
              validator: _required,
              decoration: InputDecoration(
                labelText: context.tr('portfolio.workTitle'),
              ),
            ),
            TextFormField(
              controller: _description,
              maxLength: 2000,
              maxLines: 3,
              validator: _required,
              decoration: InputDecoration(
                labelText: context.tr('prof.businessDescription'),
              ),
            ),
            DropdownButtonFormField<int>(
              initialValue: categories.any((c) => c.id == _category)
                  ? _category
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.tr('complaint.category'),
              ),
              validator: (value) =>
                  value == null ? context.tr('complaint.required') : null,
              items: [
                for (final category in categories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(context.catalog(category.raw, 'name') ?? ''),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _category = value),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      final today = DateTime.now();
                      final day = await showDatePicker(
                        context: context,
                        initialDate: _day ?? today,
                        firstDate: DateTime(1970),
                        lastDate: today,
                      );
                      if (mounted && day != null) setState(() => _day = day);
                    },
              child: Text(
                _day == null ? context.tr('portfolio.date') : _date(_day!),
              ),
            ),
            TextFormField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: context.tr('portfolio.order'),
              ),
              validator: (value) => int.tryParse(value?.trim() ?? '') == null
                  ? context.tr('complaint.required')
                  : null,
            ),
            SwitchListTile(
              title: Text(context.tr('portfolio.visible')),
              value: _visible,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _visible = value),
            ),
            if (widget.row != null)
              CheckboxListTile(
                title: Text(context.tr('portfolio.replace')),
                value: _replace,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _replace = value ?? false),
              ),
            Text(context.tr('portfolio.consent')),
            DraftPicker(drafts: _drafts, disabled: _busy),
            FilledButton(
              onPressed: _busy || _day == null ? null : _save,
              child: Text(context.tr('save')),
            ),
          ],
        ),
      ),
    );
  }
}

class PartnerReviewManager extends ConsumerStatefulWidget {
  const PartnerReviewManager({super.key});
  @override
  ConsumerState<PartnerReviewManager> createState() =>
      _PartnerReviewManagerState();
}

class _PartnerReviewManagerState extends ConsumerState<PartnerReviewManager> {
  List<JsonMap>? _rows;
  bool _loading = false;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = asMapList(
        await ref.read(apiClientProvider).get('/provider/reviews'),
      );
      if (mounted) setState(() => _rows = rows);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reply(JsonMap row) async {
    String text = toStr(row['provider_response']) ?? '';
    final response = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.tr('complaint.reply')),
        content: TextFormField(
          initialValue: text,
          maxLength: 1000,
          maxLines: 3,
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, text.trim()),
            child: Text(dialog.tr('save')),
          ),
        ],
      ),
    );
    if (!mounted || response == null || response.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .post('/reviews/${row['id']}/reply', body: {'response': response});
      if (mounted) await _load();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      OutlinedButton(
        onPressed: _loading ? null : _load,
        child: Text(context.tr('prov.reviews')),
      ),
      for (final row in _rows ?? <JsonMap>[])
        Card(
          child: ListTile(
            title: Text('★ ${row['rating']} · ${row['comment'] ?? ''}'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (row['provider_response'] != null)
                  Text('${row['provider_response']}'),
                FeatureAssetGallery(assets: row['media'], onRefresh: _load),
              ],
            ),
            trailing: IconButton(
              icon: const Icon(Icons.reply),
              tooltip: context.tr('complaint.reply'),
              onPressed: () => _reply(row),
            ),
          ),
        ),
    ],
  );
}
