import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import 'common.dart';

/// Compact building blocks shared by the customer booking and partner job detail screens.

/// White rounded card with a hairline border and compact padding.
class DetailCard extends StatelessWidget {
  const DetailCard({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Brand.line),
    ),
    child: child,
  );
}

/// One navigable row: leading icon, label, optional count badge and a chevron (about 48 dp tall).
class ActionTile extends StatelessWidget {
  const ActionTile({super.key, required this.icon, required this.label, this.onTap, this.count, this.busy = false, this.color});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final int? count;
  final bool busy;
  final Color? color;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: busy ? null : onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          Icon(icon, size: 21, color: color ?? Brand.blue),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: color ?? Brand.ink))),
          if (busy)
            const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
          else if (count != null)
            Container(
              constraints: const BoxConstraints(minWidth: 24),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: Brand.bg, borderRadius: BorderRadius.circular(999), border: Border.all(color: Brand.line)),
              child: Text('$count', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Brand.muted)),
            ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 22, color: Brand.muted),
        ]),
      ),
    ),
  );
}

/// A card of [ActionTile]s separated by hairlines; hidden (zero-size) children are skipped.
class ActionGroup extends StatelessWidget {
  const ActionGroup({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final visible = children.where((child) => child is! SizedBox || child.width != 0 || child.height != 0).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.line),
      ),
      child: Column(children: [
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, indent: 45),
          visible[i],
        ],
      ]),
    );
  }
}

/// Round outlined icon button used for Call / Chat next to a name.
class RoundIconAction extends StatelessWidget {
  const RoundIconAction({super.key, required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: Brand.line, width: 1.2)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(dimension: 42, child: Icon(icon, size: 20, color: Brand.blue)),
      ),
    ),
  );
}

/// The 4-digit start code shown as separate boxed digits.
class StartCodeCard extends StatelessWidget {
  const StartCodeCard({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: BoxDecoration(
      color: Brand.blueSoft,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFD5E2FB)),
    ),
    child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.verified_user_outlined, size: 18, color: Brand.blue),
        const SizedBox(width: 6),
        Flexible(child: Text(context.tr('bk.startCode'), style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.blue, fontSize: 15))),
      ]),
      const SizedBox(height: 8),
      Semantics(
        label: '${context.tr('bk.startCode')} ${code.split('').join(' ')}',
        excludeSemantics: true,
        // Digit boxes have a fixed size, so the digits are capped at 1.3x text scaling.
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final digit in code.split(''))
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 42,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFC9D8F5)),
              ),
              child: Text(digit, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Brand.ink)),
            ),
        ])),
      ),
      const SizedBox(height: 8),
      Text(context.tr('bk.startCode.help'), textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Brand.muted, height: 1.3)),
    ]),
  );
}

/// Small pill drawn over the map (status or ETA / distance).
class MapPill extends StatelessWidget {
  const MapPill({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8, offset: Offset(0, 2))],
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Brand.ink),
      child: child,
    ),
  );
}

/// Coloured status dot followed by a label, e.g. "● On the way".
class StatusDotLabel extends StatelessWidget {
  const StatusDotLabel({super.key, required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 6),
    Flexible(child: Text(label, overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color))),
  ]);
}

/// Bottom sheet listing the booking's status history (newest last), with a connecting line.
Future<void> showTimelineSheet(BuildContext context, List<({String title, String subtitle, bool current})> entries) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Text(sheet.tr('bk.timeline'), style: Theme.of(sheet).textTheme.titleMedium),
              const SizedBox(height: 12),
              for (var i = 0; i < entries.length; i++)
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(width: 14, child: Column(children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        width: 12, height: 12,
                        decoration: BoxDecoration(
                          color: entries[i].current ? Brand.blue : Brand.green, shape: BoxShape.circle),
                      ),
                      if (i < entries.length - 1) Expanded(child: Container(width: 2, color: Brand.line)),
                    ])),
                    const SizedBox(width: 12),
                    Expanded(child: Padding(
                      padding: EdgeInsets.only(bottom: i == entries.length - 1 ? 0 : 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(entries[i].title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (entries[i].subtitle.isNotEmpty)
                          Text(entries[i].subtitle, style: Theme.of(sheet).textTheme.bodySmall),
                      ]),
                    )),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
