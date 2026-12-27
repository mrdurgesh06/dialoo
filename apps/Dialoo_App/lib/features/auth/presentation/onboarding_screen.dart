import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/common.dart';
import '../domain/app_user.dart';

/// Language selection -> 3 intro pages -> Customer / Partner role selection.
/// Only non-sensitive preferences are stored (language, "onboarded", chosen side).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pc = PageController();
  int _page = 0; // 0 language, 1-3 intro, 4 role
  static const _last = 4;

  void _go(int p) => _pc.animateToPage(p,
      duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  Future<void> _finish(Actor role) async {
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setBool(PrefsKeys.onboarded, true);
    await prefs.setString(PrefsKeys.role, actorWire(role));
    if (mounted) context.go('/login?role=${actorWire(role).toLowerCase()}');
  }

  Future<void> _guest() async {
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setBool(PrefsKeys.onboarded, true);
    await prefs.setString(PrefsKeys.role, 'CUSTOMER');
    if (mounted) context.go('/c/home');
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: (_page > 0 && _page < _last)
                ? TextButton(
                    onPressed: () => _go(_last),
                    child: Text(context.tr('skip')))
                : const SizedBox(height: 48),
          ),
          Expanded(
            child: PageView(
              controller: _pc,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                _LanguagePage(
                  current: locale.languageCode,
                  onPick: (c) => ref.read(localeProvider.notifier).set(c),
                ),
                _IntroPage(
                    icon: Icons.handyman_rounded,
                    title: context.tr('onb.1.t'),
                    sub: context.tr('onb.1.s')),
                _IntroPage(
                    icon: Icons.bolt_rounded,
                    title: context.tr('onb.2.t'),
                    sub: context.tr('onb.2.s')),
                _IntroPage(
                    icon: Icons.location_on_rounded,
                    title: context.tr('onb.3.t'),
                    sub: context.tr('onb.3.s')),
                _RolePage(onPick: _finish, onGuest: _guest),
              ],
            ),
          ),
          if (_page < _last)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < _last; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: 7,
                      width: i == _page ? 22 : 7,
                      decoration: BoxDecoration(
                          color: i == _page ? Brand.blue : Brand.line,
                          borderRadius: BorderRadius.circular(8)),
                    ),
                ]),
                const SizedBox(height: 16),
                BusyButton(
                    label: context.tr('next'), onPressed: () => _go(_page + 1)),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _LanguagePage extends StatelessWidget {
  const _LanguagePage({required this.current, required this.onPick});
  final String current;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => _PageContent(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image.asset('assets/images/dialoo-logo-wide.webp',
              width: 150,
              height: 56,
              fit: BoxFit.contain,
              semanticLabel: 'Dialoo'),
          const SizedBox(height: 20),
          Text(context.tr('lang.choose'),
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          for (final c in const ['en', 'hi'])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(Brand.radius),
                onTap: () => onPick(c),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: current == c ? Brand.blueSoft : Colors.white,
                    border: Border.all(
                        color: current == c ? Brand.blue : Brand.line,
                        width: 1.6),
                    borderRadius: BorderRadius.circular(Brand.radius),
                  ),
                  child: Row(children: [
                    Expanded(
                        child: Text(c == 'en' ? 'English' : 'हिन्दी',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700))),
                    if (current == c)
                      const Icon(Icons.check_circle, color: Brand.blue),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

class _IntroPage extends StatelessWidget {
  const _IntroPage(
      {required this.icon, required this.title, required this.sub});
  final IconData icon;
  final String title, sub;
  @override
  Widget build(BuildContext context) => _PageContent(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 168,
            height: 168,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: Brand.blueSoft, shape: BoxShape.circle),
            child: Icon(icon, size: 74, color: Brand.blue),
          ),
          const SizedBox(height: 32),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          Text(sub,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Brand.muted, fontSize: 15)),
        ]),
      );
}

class _RolePage extends StatelessWidget {
  const _RolePage({required this.onPick, required this.onGuest});
  final ValueChanged<Actor> onPick;
  final VoidCallback onGuest;
  @override
  Widget build(BuildContext context) => _PageContent(
        padding: const EdgeInsets.all(24),
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr('role.choose'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 24),
              _RoleCard(
                  emoji: '🙋',
                  title: context.tr('role.customer'),
                  sub: context.tr('role.customer.sub'),
                  onTap: () => onPick(Actor.customer)),
              const SizedBox(height: 12),
              _RoleCard(
                  emoji: '🧰',
                  title: context.tr('role.partner'),
                  sub: context.tr('role.partner.sub'),
                  onTap: () => onPick(Actor.provider)),
              const SizedBox(height: 20),
              TextButton(onPressed: onGuest, child: Text(context.tr('guest'))),
            ]),
      );
}

class _RoleCard extends StatelessWidget {
  const _RoleCard(
      {required this.emoji,
      required this.title,
      required this.sub,
      required this.onTap});
  final String emoji, title, sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(Brand.radius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              border: Border.all(color: Brand.line, width: 1.6),
              borderRadius: BorderRadius.circular(Brand.radius)),
          child: Row(children: [
            EmojiAvatar(emoji, size: 56),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(sub, style: Theme.of(context).textTheme.bodySmall),
                ])),
            const Icon(Icons.chevron_right_rounded, color: Brand.muted),
          ]),
        ),
      );
}

class _PageContent extends StatelessWidget {
  const _PageContent({required this.padding, required this.child});
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, constraints) => SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - padding.vertical)
                    .clamp(0.0, double.infinity)
                    .toDouble()),
            child: child,
          ),
        ),
      );
}
