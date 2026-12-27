import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/feature_media.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';

class ReviewEditor extends ConsumerStatefulWidget {
  const ReviewEditor({super.key, required this.bookingId});
  final int bookingId;

  @override
  ConsumerState<ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends ConsumerState<ReviewEditor> {
  final _drafts = DraftAttachments('REVIEW');
  final _comment = TextEditingController();
  JsonMap? _existing;
  int _rating = 5;
  bool _busy = true;
  bool _replace = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final row = asMap(
        await ref
            .read(apiClientProvider)
            .get('/bookings/${widget.bookingId}/my-review'),
      );
      if (!mounted) return;
      setState(() {
        _existing = row;
        _rating = toInt(row['rating']) ?? 5;
        _comment.text = toStr(row['comment']) ?? '';
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy || _existing == null) return;
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    try {
      await _drafts.save(api, (ids) async {
        final id = toInt(_existing?['id']);
        final body = {
          'rating': _rating,
          'comment': _comment.text.trim(),
          'drafts': ids,
        };
        if (id == null) {
          await api.post(
            '/reviews',
            body: {...body, 'bookingId': widget.bookingId},
          );
        } else {
          await api.put(
            '/reviews/$id',
            idempotent: false,
            body: {...body, 'replaceMedia': _replace},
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
  void dispose() {
    _drafts.dispose();
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final row = _existing;
    final editable =
        row != null && (row['id'] == null || toBool(row['editable']));
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        children: [
          Text(
            context.tr('bk.rate'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (_busy) const LinearProgressIndicator(),
          if (row == null && !_busy)
            TextButton(onPressed: _load, child: Text(context.tr('retry'))),
          if (row != null) ...[
            Wrap(
              children: [
                for (var n = 1; n <= 5; n++)
                  IconButton(
                    tooltip: '$n ★',
                    icon: Icon(
                      n <= _rating ? Icons.star : Icons.star_border,
                      color: n <= _rating ? const Color(0xFFB57900) : const Color(0xFF687383),
                    ),
                    onPressed: _busy || !editable
                        ? null
                        : () => setState(() => _rating = n),
                  ),
              ],
            ),
            TextField(
              controller: _comment,
              decoration: InputDecoration(labelText: context.tr('review.comment')),
              readOnly: !editable || _busy,
              maxLength: 1000,
              maxLines: 3,
            ),
            FeatureAssetGallery(assets: row['media'], onRefresh: _load),
            if (editable) ...[
              if (asMapList(row['media']).isNotEmpty)
                CheckboxListTile(
                  title: Text(context.tr('portfolio.replace')),
                  value: _replace,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _replace = value ?? false),
                ),
              DraftPicker(drafts: _drafts, disabled: _busy),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(context.tr('save')),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
