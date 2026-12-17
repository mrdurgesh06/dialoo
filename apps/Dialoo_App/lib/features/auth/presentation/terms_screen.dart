import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/common.dart';

/// Renders assets/legal/terms.json, which is generated 1:1 from apps/web/src/features/legal/termsContent.js.
class TermsScreen extends StatefulWidget {
  const TermsScreen({super.key});
  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  late final Future<JsonMap> _doc = rootBundle
      .loadString('assets/legal/terms.json')
      .then((s) => asMap(jsonDecode(s)));

  @override
  Widget build(BuildContext context) => FutureBuilder<JsonMap>(
    future: _doc,
    builder: (context, snap) {
      if (snap.hasError) {
        return Scaffold(
          appBar: AppBar(),
          body: ErrorState(error: snap.error!),
        );
      }
      if (!snap.hasData) {
        return Scaffold(appBar: AppBar(), body: const SkeletonList());
      }
      final doc = snap.data!;
      final tabs = asMap(doc['tabs']);
      final keys = tabs.keys.toList();
      return DefaultTabController(
        length: keys.length,
        child: Scaffold(
          appBar: AppBar(
            title: Text(context.tr('prof.terms')),
            bottom: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final k in keys)
                  Tab(
                    text:
                        (asMap(tabs[k])['label'] as List)
                            .map((e) => '$e')
                            .toList()[Localizations.localeOf(context)
                                    .languageCode ==
                                'hi'
                            ? 1
                            : 0],
                  ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              for (final k in keys)
                _TermsTab(
                  tab: asMap(tabs[k]),
                  version: '${doc['version']}',
                  effective: '${doc['effective']}',
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _TermsTab extends StatelessWidget {
  const _TermsTab({
    required this.tab,
    required this.version,
    required this.effective,
  });
  final JsonMap tab;
  final String version, effective;

  @override
  Widget build(BuildContext context) {
    final hi = Localizations.localeOf(context).languageCode == 'hi';
    final sections = asMapList(tab['sections']);
    final summary = (tab['hindi'] is List)
        ? (tab['hindi'] as List).map((e) => '$e').toList()
        : <String>[];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tab['title']}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'v$version · $effective',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if ('${tab['lead'] ?? ''}'.isNotEmpty) Text('${tab['lead']}'),
        if (hi && summary.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Brand.blueSoft,
              borderRadius: BorderRadius.circular(Brand.radius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final p in summary)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('• $p'),
                  ),
              ],
            ),
          ),
        ],
        for (final s in sections) ...[
          const SizedBox(height: 22),
          Text('${s['title']}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final block in (s['body'] as List? ?? const []))
            if (block is List)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in block)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, left: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('•  '),
                            Expanded(child: Text('$item')),
                          ],
                        ),
                      ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('$block'),
              ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }
}
