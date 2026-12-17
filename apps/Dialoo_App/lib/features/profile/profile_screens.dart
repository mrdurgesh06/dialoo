import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/providers.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';
import '../booking/booking_data.dart';
import '../catalog/catalog_data.dart';
import '../catalog/catalog_screens.dart';
import '../partner/partner_avatar.dart';
import '../partner/partner_data.dart';
import 'profile_appearance.dart';
import 'business_profile_editor.dart';
import 'partner_portfolio.dart';
import 'weekly_schedule.dart';
import 'mobile_change.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.partner = false});
  final bool partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final u = s.user;
    final avatar =
        partner && u != null ? ref.watch(partnerAvatarProvider(u.id)) : 0;
    final business = partner && u != null
        ? ref.watch(partnerProfileProvider).valueOrNull
        : null;
    Widget tile(IconData i, String key, VoidCallback f) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Card(
              child: ListTile(
            leading: CircleAvatar(
                radius: 17,
                backgroundColor: Brand.blueSoft,
                child: Icon(i, size: 19, color: Brand.blue)),
            title: Text(context.tr(key),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: f,
          )),
        );
    return Scaffold(
      appBar: AppBar(
          title:
              Text(context.tr(partner ? 'prof.partnerTitle' : 'prof.title'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (u == null)
          Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                const EmojiAvatar('👋', size: 72),
                const SizedBox(height: 16),
                BusyButton(
                    label: context.tr('prof.signin'),
                    onPressed: () => context.go('/login'))
              ]))
        else
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Brand.line)),
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              if (partner)
                InkWell(
                  borderRadius: BorderRadius.circular(40),
                  onTap: () => _pickAvatar(context, ref, u.id),
                  child: PartnerAvatar(index: avatar, size: 64),
                )
              else
                CircleAvatar(
                    radius: 32,
                    backgroundColor: Brand.blueSoft,
                    child: Text(
                        u.fullName.isEmpty ? '?' : u.fullName[0].toUpperCase(),
                        style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Brand.blue))),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(u.fullName,
                        style: Theme.of(context).textTheme.titleLarge),
                    Text(u.phone, style: Theme.of(context).textTheme.bodySmall),
                    if (u.email != null)
                      Text(u.email!,
                          style: Theme.of(context).textTheme.bodySmall)
                  ])),
              IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => _EditProfileSheet(user: u))),
            ]),
          ),
        if (u != null)
          ProfileAppearance(
            key: ValueKey((u.id, partner)),
            partner: partner,
            fallback: partner
                ? PartnerAvatar(index: avatar, size: 64)
                : const CircleAvatar(radius: 32, child: Icon(Icons.person_outline)),
          ),
        if (u != null)
          tile(Icons.phone_android_outlined, 'mobile.change', () async {
            final result = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
              builder: (_) => const MobileChangeSheet());
            if (result == true && context.mounted) {
              await ref.read(sessionProvider.notifier).clearAfterCredentialChange();
              if (context.mounted) context.go('/login');
            }
          }),
        const SizedBox(height: 8),
        if (!partner && u != null) ...[
          tile(Icons.location_on_outlined, 'prof.addresses',
              () => context.push('/c/addresses')),
          tile(Icons.favorite_border, 'prof.favourites',
              () => context.push('/c/favourites')),
          tile(Icons.emergency_outlined, 'prof.emergency',
              () => context.push('/c/emergency')),
          tile(Icons.key_outlined, 'prof.rentals',
              () => context.push('/c/rentals')),
          tile(Icons.engineering_outlined, 'prof.projects',
              () => context.push('/c/projects')),
        ],
        if (partner && u != null) ...[
          const SizedBox(height: 10),
          Text(context.tr('prof.business'),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (business != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(business.businessName,
                          style: Theme.of(context).textTheme.titleMedium),
                      if (context.catalog(business.raw, 'category') case final category?)
                        Text(category,
                            style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      Wrap(spacing: 14, runSpacing: 6, children: [
                        Text(context.tr(
                            business.availableNow ? 'p.online' : 'p.offline')),
                        RatingPill(
                            rating: business.rating,
                            count: business.reviewCount),
                      ]),
                    ]),
              ),
            ),
          if (business != null)
            tile(Icons.edit_outlined, 'prof.editBusiness', () => showModalBottomSheet<void>(
              context: context, isScrollControlled: true,
              builder: (_) => BusinessProfileEditor(profile: business),
            )),
          tile(Icons.account_circle_outlined, 'prof.avatar',
              () => _pickAvatar(context, ref, u.id)),
          if (business != null) ...[const WeeklySchedule(), const PartnerPortfolio(), const PartnerReviewManager()],
          tile(Icons.workspace_premium_outlined, 'p.sub.title',
              () => context.push('/p/subscription')),
        ],
        const SizedBox(height: 10),
        Text(context.tr('prof.settings'),
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        tile(
            Icons.language,
            'prof.language',
            () => showModalBottomSheet<void>(
                context: context, builder: (_) => const _LanguageSheet())),
        tile(
            Icons.help_outline,
            'prof.help',
            () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                        title: Text(ctx.tr('prof.help')),
                        content: Text(ctx.tr('help.body')),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: Text(ctx.tr('close')))
                        ]))),
        tile(Icons.description_outlined, 'prof.terms',
            () => context.push('/terms')),
        if (u != null)
          tile(Icons.logout, 'prof.logout', () async {
            if (await confirmDialog(context,
                title: context.tr('prof.logout.ask'),
                yes: context.tr('prof.logout'),
                danger: true)) {
              await ref.read(sessionProvider.notifier).logout();
            }
          }),
        const SizedBox(height: 8),
        const SizedBox(height: 24),
      ]),
    );
  }

  Future<void> _pickAvatar(
      BuildContext context, WidgetRef ref, int userId) async {
    final current = ref.read(partnerAvatarProvider(userId));
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            children: [
              Text(sheetContext.tr('prof.avatar'),
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(sheetContext.tr('prof.avatarLocal')),
              const SizedBox(height: 14),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (var i = 0; i <= partnerAvatarOptions; i++)
                  Semantics(
                    selected: i == current,
                    child: IconButton(
                      tooltip: i == 0
                          ? sheetContext.tr('prof.avatarDefault')
                          : '${sheetContext.tr('prof.avatar')} $i',
                      onPressed: () => Navigator.pop(sheetContext, i),
                      style: IconButton.styleFrom(
                        side: BorderSide(
                            color: i == current ? Brand.blue : Brand.line,
                            width: 2),
                      ),
                      icon: PartnerAvatar(index: i),
                    ),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (selected != null && context.mounted) {
      try {
        await ref.read(partnerAvatarProvider(userId).notifier).select(selected);
      } catch (error) {
        if (context.mounted) showError(context, error);
      }
    }
  }
}

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = ref.watch(localeProvider).languageCode;
    Future<void> pick(String c) async {
      await ref.read(localeProvider.notifier).set(c);
      final s = ref.read(sessionProvider);
      if (s.isAuthed) {
        try {
          final u =
              await ref.read(authRepositoryProvider).updateMe(language: c);
          ref
              .read(sessionProvider.notifier)
              .updateUser(u.copyWith(language: c));
        } catch (_) {}
      }
      if (context.mounted) Navigator.pop(context);
    }

    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final c in const ['en', 'hi'])
          ListTile(
              title: Text(c == 'en' ? 'English' : 'हिन्दी'),
              trailing: cur == c
                  ? const Icon(Icons.check_circle, color: Brand.blue)
                  : null,
              onTap: () => pick(c)),
      ]),
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.user});
  final AppUser user;
  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  late final _name = TextEditingController(text: widget.user.fullName);
  late final _email = TextEditingController(text: widget.user.email ?? '');
  final _key = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 4, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: Form(
          key: _key,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: context.tr('reg.name')),
                validator: (v) =>
                    Validators.name(v) == null ? null : context.tr('v.name')),
            const SizedBox(height: 12),
            TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: context.tr('reg.email')),
                validator: (v) => Validators.optionalEmail(v) == null
                    ? null
                    : context.tr('v.email')),
            const SizedBox(height: 16),
            BusyButton(
              label: context.tr('save'),
              busy: _busy,
              onPressed: () async {
                if (!_key.currentState!.validate()) return;
                setState(() => _busy = true);
                try {
                  final u = await ref
                      .read(authRepositoryProvider)
                      .updateMe(fullName: _name.text, email: _email.text);
                  ref.read(sessionProvider.notifier).updateUser(u);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) showError(context, e);
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
            ),
          ]),
        ),
      );
}

class FavouritesScreen extends ConsumerWidget {
  const FavouritesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favs = ref.watch(favouritesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('prof.favourites'))),
      body: favs.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
            error: e, onRetry: () => ref.invalidate(favouritesProvider)),
        data: (ids) => ids.isEmpty
            ? EmptyState(
                icon: Icons.favorite_border, title: context.tr('fav.none'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: ids.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => Consumer(builder: (_, ref, __) {
                  final p = ref.watch(providerDetailProvider(ids[i]));
                  return p.when(
                      loading: () => const SkeletonBox(height: 100, radius: 14),
                      error: (_, __) => ListTile(
                        leading: const Icon(Icons.person_off_outlined),
                        title: Text(context.tr('fav.unavailable')),
                        trailing: TextButton(
                          onPressed: () => ref.invalidate(providerDetailProvider(ids[i])),
                          child: Text(context.tr('retry')),
                        ),
                      ),
                      data: (d) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PartnerCard(p: d),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton(
                              onPressed: () => context.push('/c/checkout/${d.id}'),
                              child: Text(context.tr('prov.book')),
                            ),
                          ),
                        ],
                      ));
                }),
              ),
      ),
    );
  }
}
