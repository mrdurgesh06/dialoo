import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/feature_media.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/detail_parts.dart';

class BookingComplaintsButton extends StatelessWidget {
  const BookingComplaintsButton({super.key, required this.bookingId, this.tile = false});
  final int bookingId;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    void open() => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ComplaintSheet(bookingId: bookingId),
    );
    if (tile) return ActionTile(icon: Icons.support_agent, label: context.tr('complaint.title'), onTap: open);
    return OutlinedButton.icon(
      icon: const Icon(Icons.support_agent),
      onPressed: open,
      label: Text(context.tr('complaint.title')),
    );
  }
}

class _ComplaintSheet extends ConsumerStatefulWidget {
  const _ComplaintSheet({required this.bookingId});
  final int bookingId;

  @override
  ConsumerState<_ComplaintSheet> createState() => _ComplaintSheetState();
}

class _ComplaintSheetState extends ConsumerState<_ComplaintSheet> {
  static const _categories = [
    'SERVICE_QUALITY',
    'PAYMENT',
    'INCOMPLETE_WORK',
    'EXTRA_CHARGES',
    'BEHAVIOUR',
    'DAMAGE',
    'NO_SHOW',
    'CANCELLATION',
    'OTHER',
  ];
  final _subject = TextEditingController();
  final _description = TextEditingController();
  final _message = TextEditingController();
  final _drafts = DraftAttachments('COMPLAINT');
  final _form = GlobalKey<FormState>();
  String _category = _categories.first;
  List<JsonMap> _tickets = [];
  JsonMap? _ticket;
  bool _creating = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  Future<void> _load() async {
    final items = asMapList(
      await ref
          .read(apiClientProvider)
          .get('/bookings/${widget.bookingId}/complaints'),
    );
    if (mounted) setState(() => _tickets = items);
  }

  Future<void> _open(int id) async {
    final ticket = asMap(
      await ref.read(apiClientProvider).get('/complaints/$id'),
    );
    if (mounted) setState(() => _ticket = ticket);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? context.tr('complaint.required')
      : null;

  @override
  void dispose() {
    _subject.dispose();
    _description.dispose();
    _message.dispose();
    _drafts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    final ticketId = toInt(ticket?['id']);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .75,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          children: [
            Text(
              context.tr('complaint.title'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_creating || ticket != null)
              TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          _creating = false;
                          _ticket = null;
                        });
                        _run(_load);
                      },
                child: Text(context.tr('back')),
              ),
            if (ticket == null && !_creating) ...[
              for (final row in _tickets)
                ListTile(
                  title: Text(toStr(row['subject']) ?? ''),
                  subtitle: Text(toStr(row['ticket_number']) ?? ''),
                  onTap: _busy
                      ? null
                      : () => _run(() => _open(toInt(row['id'])!)),
                ),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => setState(() => _creating = true),
                child: Text(context.tr('complaint.new')),
              ),
            ],
            if (_creating)
              Form(
                key: _form,
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('complaint.category'),
                      ),
                      items: [
                        for (final id in _categories)
                          DropdownMenuItem(
                            value: id,
                            child: Text(context.tr('complaint.$id')),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (id) => setState(() => _category = id!),
                    ),
                    TextFormField(
                      controller: _subject,
                      maxLength: 160,
                      validator: _required,
                      decoration: InputDecoration(
                        labelText: context.tr('complaint.subject'),
                      ),
                    ),
                    TextFormField(
                      controller: _description,
                      maxLength: 2000,
                      maxLines: 4,
                      validator: _required,
                      decoration: InputDecoration(
                        labelText: context.tr('complaint.description'),
                      ),
                    ),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () {
                              if (!_form.currentState!.validate()) return;
                              _run(() async {
                                final result = asMap(
                                  await ref
                                      .read(apiClientProvider)
                                      .post(
                                        '/bookings/${widget.bookingId}/complaints',
                                        body: {
                                          'category': _category,
                                          'subject': _subject.text.trim(),
                                          'description': _description.text
                                              .trim(),
                                        },
                                      ),
                                );
                                if (!mounted) return;
                                setState(() => _creating = false);
                                await _open(toInt(result['id'])!);
                              });
                            },
                      child: Text(context.tr('complaint.submit')),
                    ),
                  ],
                ),
              ),
            if (ticket != null) ...[
              Text(
                toStr(ticket['subject']) ?? '',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(toStr(ticket['ticket_number']) ?? ''),
              Text(context.tr('complaint.${ticket['status']}')),
              Text(toStr(ticket['description']) ?? ''),
              FeatureAssetGallery(assets: ticket['evidence'], onRefresh: () => _run(() => _open(toInt(ticket['id'])!))),
              if (!['CLOSED', 'RESOLVED'].contains(ticket['status']) && ticketId != null) ...[
                DraftPicker(drafts: _drafts, disabled: _busy),
                ListenableBuilder(listenable: _drafts, builder: (context, _) => OutlinedButton(
                  onPressed: _busy || _drafts.files.isEmpty ? null : () => _run(() {
                    final api = ref.read(apiClientProvider);
                    return _drafts.save(api, (drafts) async {
                      await api.post('/complaints/$ticketId/evidence', body: {'drafts': drafts});
                      if (mounted) await _open(ticketId);
                    });
                  }), child: Text(context.tr('complaint.evidence')),
                )),
              ],

              for (final event in asMapList(ticket['timeline']))
                ListTile(
                  title: Text(context.tr('complaint.${event['author_side']}')),
                  subtitle: Text(
                    toStr(event['note']) ??
                        context.tr('complaint.${event['status']}'),
                  ),
                ),
              if (!['CLOSED', 'RESOLVED'].contains(ticket['status']) &&
                  ticketId != null) ...[
                TextField(
                  controller: _message,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    labelText: context.tr('complaint.reply'),
                  ),
                ),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () {
                          final message = _message.text.trim();
                          if (message.isEmpty) return;
                          _run(() async {
                            await ref
                                .read(apiClientProvider)
                                .post(
                                  '/complaints/$ticketId/messages',
                                  body: {'note': message},
                                );
                            if (!mounted) return;
                            _message.clear();
                            await _open(ticketId);
                          });
                        },
                  child: Text(context.tr('complaint.send')),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
