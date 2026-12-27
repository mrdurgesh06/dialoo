import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../addresses/location_controller.dart';

/// ExtrasController endpoints: /emergencies, /rentals, /projects (each feature-flagged server side).
class ExtrasRepository {
  ExtrasRepository(this._api);
  final ApiClient _api;
  Future<void> emergency({
    required String type,
    required String address,
    required String phone,
    String? description,
  }) => _api.post(
    '/emergencies',
    body: {
      'emergencyType': type,
      'address': address,
      'contactPhone': phone,
      if (description != null && description.isNotEmpty)
        'description': description,
    },
  );
  Future<List<JsonMap>> rentals() async =>
      asMapList(await _api.get('/rentals', auth: false));
  Future<void> createRental({
    required String title,
    required String category,
    required String city,
    required num pricePerDay,
    String? description,
  }) => _api.post(
    '/rentals',
    body: {
      'title': title,
      'category': category,
      'city': city,
      'pricePerDay': pricePerDay,
      if (description != null && description.isNotEmpty)
        'description': description,
    },
  );
  Future<List<JsonMap>> projects() async =>
      asMapList(await _api.get('/projects', auth: false));
  Future<void> createProject({
    required String title,
    required String category,
    required String scope,
    required String city,
    num? budgetMin,
    num? budgetMax,
    String? timeline,
  }) => _api.post(
    '/projects',
    body: {
      'title': title,
      'category': category,
      'scopeDescription': scope,
      'city': city,
      if (budgetMin != null) 'budgetMin': budgetMin,
      if (budgetMax != null) 'budgetMax': budgetMax,
      if (timeline != null && timeline.isNotEmpty) 'timeline': timeline,
    },
  );
}

final extrasRepositoryProvider = Provider<ExtrasRepository>(
  (ref) => ExtrasRepository(ref.watch(apiClientProvider)),
);
final rentalsProvider = FutureProvider.autoDispose<List<JsonMap>>(
  (ref) => ref.watch(extrasRepositoryProvider).rentals(),
);
final projectsProvider = FutureProvider.autoDispose<List<JsonMap>>(
  (ref) => ref.watch(extrasRepositoryProvider).projects(),
);

class EmergencyScreen extends ConsumerStatefulWidget {
  const EmergencyScreen({super.key});
  @override
  ConsumerState<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends ConsumerState<EmergencyScreen> {
  final _form = GlobalKey<FormState>();
  String _type = 'MEDICAL';
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _desc = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _address.text = ref.read(serviceLocationProvider).location?.address ?? '';
  }

  @override
  void dispose() {
    _address.dispose();
    _phone.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(extrasRepositoryProvider)
          .emergency(
            type: _type,
            address: _address.text.trim(),
            phone: Validators.normalizeMobile(_phone.text),
            description: _desc.text.trim(),
          );
      if (mounted) {
        showSnack(context, context.tr('em.sent'));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('em.title'))),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _type,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('em.type')),
            items: [
              for (final t in [
                'MEDICAL',
                'FIRE',
                'ACCIDENT',
                'GAS_LEAK',
                'ELECTRICAL',
                'OTHER',
              ])
                DropdownMenuItem(
                  value: t,
                  child: Text(
                    context.tr('em.type.$t'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            maxLines: 2,
            decoration: InputDecoration(labelText: context.tr('em.address')),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? context.tr('v.required')
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: context.tr('em.phone')),
            validator: (v) =>
                Validators.mobile(v) == null ? null : context.tr('v.mobile'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _desc,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(labelText: context.tr('em.desc')),
          ),
          const SizedBox(height: 12),
          BusyButton(
            label: context.tr('em.send'),
            busy: _busy,
            onPressed: _send,
          ),
        ],
      ),
    ),
  );
}

class _JsonList extends StatelessWidget {
  const _JsonList({
    required this.title,
    required this.icon,
    required this.async,
    required this.line,
    required this.onRetry,
  });
  final String title;
  final IconData icon;
  final AsyncValue<List<JsonMap>> async;
  final (String, String) Function(JsonMap) line;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => async.when(
    loading: () => const SkeletonList(),
    error: (e, _) => ErrorState(error: e, onRetry: onRetry),
    data: (items) => items.isEmpty
        ? EmptyState(title: title, icon: icon)
        : ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final (t, s) = line(items[i]);
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Brand.blueSoft,
                    child: Icon(icon, color: Brand.blue),
                  ),
                  title: Text(
                    t,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: Text(s),
                ),
              );
            },
          ),
  );
}

class RentalsScreen extends ConsumerWidget {
  const RentalsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rent.title'))),
    body: _JsonList(
      title: context.tr('rent.title'),
      icon: Icons.key_outlined,
      async: ref.watch(rentalsProvider),
      onRetry: () => ref.invalidate(rentalsProvider),
      line: (r) => (
        '${r['title']}',
        '${r['city'] ?? ''} · ${rupees(r['price_per_day'])} ${context.tr('rent.perDay')}',
      ),
    ),
  );
}

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.tr('proj.title'))),
    body: _JsonList(
      title: context.tr('proj.title'),
      icon: Icons.engineering_outlined,
      async: ref.watch(projectsProvider),
      onRetry: () => ref.invalidate(projectsProvider),
      line: (r) =>
          ('${r['title']}', '${r['city'] ?? ''} · ${r['category'] ?? ''}'),
    ),
  );
}
