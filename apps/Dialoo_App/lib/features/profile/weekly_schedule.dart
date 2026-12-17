import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';

class WeeklySchedule extends ConsumerStatefulWidget {
  const WeeklySchedule({super.key, this.partnerId});
  final int? partnerId;

  @override
  ConsumerState<WeeklySchedule> createState() => _WeeklyScheduleState();
}

class _WeeklyScheduleState extends ConsumerState<WeeklySchedule> {
  List<JsonMap>? _rows;
  bool _busy = false;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final id = widget.partnerId;
      final rows = asMapList(
        await ref
            .read(apiClientProvider)
            .get(
              id == null ? '/provider/schedule' : '/providers/$id/schedule',
              auth: id == null,
            ),
      );
      if (mounted) setState(() => _rows = rows);
    } catch (_) {}
  }

  Future<void> _pick(JsonMap day, String key) async {
    final parts = (toStr(day[key]) ?? '09:00').split(':');
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (!mounted || time == null) return;
    String pad(int value) => value.toString().padLeft(2, '0');
    setState(() => day[key] = '${pad(time.hour)}:${pad(time.minute)}');
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = asMapList(
        await ref
            .read(apiClientProvider)
            .put('/provider/schedule', body: {'days': _rows}),
      );
      if (mounted) {
        setState(() {
          _rows = result;
          _editing = false;
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null || widget.partnerId != null && rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('schedule.title'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final day in rows)
          if (_editing)
            Wrap(
              spacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: day['opens'] != null,
                      onChanged: _busy
                          ? null
                          : (open) {
                              setState(() {
                                day['opens'] = open == true ? '09:00' : null;
                                day['closes'] = open == true ? '18:00' : null;
                              });
                            },
                    ),
                    Text(context.tr('schedule.day${day['weekday']}')),
                  ],
                ),
                if (day['opens'] != null)
                  for (final key in ['opens', 'closes'])
                    TextButton(
                      onPressed: _busy ? null : () => _pick(day, key),
                      child: Text('${day[key]}'),
                    ),
              ],
            )
          else
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(context.tr('schedule.day${day['weekday']}')),
              trailing: Text(
                day['opens'] == null
                    ? context.tr('schedule.closed')
                    : '${day['opens']}–${day['closes']}',
              ),
            ),
        if (widget.partnerId == null)
          OutlinedButton(
            onPressed: _busy
                ? null
                : _editing
                ? _save
                : () => setState(() {
                    if (rows.isEmpty) {
                      _rows = [
                        for (var i = 1; i <= 7; i++)
                          {'weekday': i, 'opens': null, 'closes': null},
                      ];
                    }
                    _editing = true;
                  }),
            child: Text(context.tr(_editing ? 'save' : 'schedule.edit')),
          ),
      ],
    );
  }
}
