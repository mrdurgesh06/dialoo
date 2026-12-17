import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../booking/active_bookings.dart';
import '../booking/booking_data.dart';
import '../catalog/catalog_data.dart';
import '../partner/partner_data.dart';

class ProfileAppearance extends ConsumerStatefulWidget {
  const ProfileAppearance({super.key, required this.fallback, this.partner = false});
  final Widget fallback;
  final bool partner;

  @override
  ConsumerState<ProfileAppearance> createState() => _ProfileAppearanceState();
}

class _ProfileAppearanceState extends ConsumerState<ProfileAppearance> {
  JsonMap _appearance = {};
  List<JsonMap> _avatars = [];
  bool _busy = false;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool choices = false}) async {
    final api = ref.read(apiClientProvider);
    try {
      final appearance = asMap(await api.get('/profile/appearance'));
      final avatars = choices
          ? asMapList(await api.get('/profile/avatars'))
          : _avatars;
      if (mounted) {
        setState(() {
          _appearance = appearance;
          _avatars = avatars;
        });
      }
    } catch (error) {
      if (mounted && choices) showError(context, error);
    }
  }

  Future<void> _save(Future<dynamic> Function() operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final appearance = asMap(await operation());
      if (mounted && !identical(_appearance, appearance)) {
        setState(() => _appearance = appearance);
        ref.invalidate(partnerProfileProvider);
        ref.invalidate(providerDetailProvider);
        ref.invalidate(providerListProvider);
        ref.invalidate(myBookingsProvider);
        ref.invalidate(activeBookingsProvider);
        ref.invalidate(bookingDetailProvider);
        ref.invalidate(bookingMessagesProvider);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload(ImageSource source) => _save(() async {
    final api = ref.read(apiClientProvider);
    final photo = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (photo == null || !mounted) return _appearance;
    final name = photo.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : (name.endsWith('.jpg') || name.endsWith('.jpeg'))
        ? 'image/jpeg'
        : null;
    if (mime == null || await photo.length() > 5 * 1024 * 1024) {
      if (mounted) showSnack(context, context.tr('photo.format'), error: true);
      return _appearance;
    }
    return api.put(
      '/profile/appearance/photo',
      idempotent: false,
      body: FormData.fromMap({
        'file': MultipartFile.fromBytes(
          await photo.readAsBytes(),
          filename: photo.name,
          contentType: DioMediaType.parse(mime),
        ),
      }),
    );
  });

  Future<void> _choose(int? id) => _save(
    () => ref
        .read(apiClientProvider)
        .put(
          '/profile/appearance/avatar',
          body: {'avatarId': id},
          idempotent: false,
        ),
  );

  @override
  Widget build(BuildContext context) {
    final url = toStr(_appearance['url']);
    final canUpload = toBool(_appearance['uploadsEnabled']);
    final hindi = Localizations.localeOf(context).languageCode == 'hi';
    final avatar = url == null
        ? widget.fallback
        : ClipOval(
            child: Image.network(
              url,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => widget.fallback,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            avatar,
            const SizedBox(width: 8),
            Expanded(
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        setState(() => _editing = !_editing);
                        if (_editing) _load(choices: true);
                      },
                child: Text(context.tr('prof.appearance')),
              ),
            ),
          ],
        ),
        if (_editing) ...[
          if (widget.partner && toBool(_appearance['personalPhoto']))
            SwitchListTile(
              title: Text(context.tr('prof.sharePhoto')),
              value: toBool(_appearance['publishPhoto']),
              onChanged: _busy ? null : (published) => _save(() => ref.read(apiClientProvider).put(
                '/profile/appearance/visibility', body: {'published': published}, idempotent: false)),
            ),

          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (canUpload)
                for (final (source, label) in [
                  (ImageSource.camera, 'photo.camera'),
                  (ImageSource.gallery, 'photo.gallery'),
                ])
                  OutlinedButton(
                    onPressed: _busy ? null : () => _upload(source),
                    child: Text(context.tr(label)),
                  ),
              if (toBool(_appearance['personalPhoto']))
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _save(
                          () => ref
                              .read(apiClientProvider)
                              .delete('/profile/appearance/photo'),
                        ),
                  child: Text(context.tr('photo.remove')),
                ),
              OutlinedButton(
                onPressed: _busy ? null : () => _choose(null),
                child: Text(context.tr('prof.avatarDefault')),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final choice in _avatars)
                if (toStr(choice['url']) case final String artwork)
                  Semantics(
                    selected:
                        !toBool(_appearance['personalPhoto']) &&
                        toInt(choice['id']) == toInt(_appearance['avatarId']),
                    child: IconButton(
                      tooltip:
                          (hindi ? toStr(choice['nameHi']) : null) ??
                          toStr(choice['name']) ??
                          '',
                      onPressed: _busy
                          ? null
                          : () => _choose(toInt(choice['id'])),
                      icon: ClipOval(
                        child: Image.network(
                          artwork,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ],
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }
}
