import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../core/providers.dart';
import 'partner_data.dart';

const partnerAvatarOptions = 7;

final partnerAvatarProvider =
    NotifierProvider.family<PartnerAvatarChoice, int, int>(
      PartnerAvatarChoice.new,
    );

class PartnerAvatarChoice extends FamilyNotifier<int, int> {
  String get _key => 'pref.partner_avatar.$arg';

  @override
  int build(int arg) {
    final profile = ref.watch(partnerProfileProvider).valueOrNull;
    return profile?.avatarIndex ??
        ref.watch(sharedPrefsProvider).getInt(_key) ??
        0;
  }

  Future<void> select(int index) async {
    if (index < 0 || index > partnerAvatarOptions) return;
    final prefs = ref.read(sharedPrefsProvider);
    final key = _key;
    await ref.read(partnerRepositoryProvider).updateProfile(avatarIndex: index);
    await prefs.setInt(key, index);
    ref.invalidate(partnerProfileProvider);
  }
}

class PartnerAvatar extends StatelessWidget {
  const PartnerAvatar({super.key, required this.index, this.size = 56});

  final int index;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.person_outline_rounded,
      color: Brand.blue,
      size: size * .55,
    );
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: Brand.blueSoft,
      child: index < 1 || index > partnerAvatarOptions
          ? fallback
          : ClipOval(
              child: Image.asset(
                'assets/partner-avatars/$index.webp',
                width: size,
                height: size,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => fallback,
              ),
            ),
    );
  }
}

class SharedPartnerImage extends StatelessWidget {
  const SharedPartnerImage({super.key, required this.url, required this.size, required this.fallback});
  final String? url;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return fallback;
    return ClipOval(child: Image.network(uri.toString(), width: size, height: size,
      fit: BoxFit.cover, cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(48, 512).toInt(), errorBuilder: (_, _, _) => fallback));
  }
}
