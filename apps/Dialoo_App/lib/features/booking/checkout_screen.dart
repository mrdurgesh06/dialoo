import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../partner/partner_avatar.dart';
import '../../app/theme/app_theme.dart';
import '../../core/localization/catalog_text.dart';
import '../../core/network/json.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../addresses/address_screens.dart' show PickedLocation;
import '../addresses/addresses_data.dart';
import '../addresses/location_controller.dart';
import '../catalog/catalog_data.dart';
import 'booking_data.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, required this.providerId, this.serviceId});
  final int providerId;
  final int? serviceId;
  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  int? _serviceId;
  String? _basisType;
  final _basis = TextEditingController();
  Timer? _basisDebounce;

  int? get _requestedMinutes => _basisType == 'HOURLY' ? int.tryParse(_basis.text.trim()) : null;
  String? get _requestedQuantity => _basisType == 'UNIT_BASED' && _basis.text.trim().isNotEmpty ? _basis.text.trim() : null;

  void _changeBasis(String type) {
    _basisType = type;
    _basisDebounce?.cancel();
    _quoteExpiry?.cancel();
    _quoteGeneration++;
    setState(() { _preview = null; _quoting = true; });
    _basisDebounce = Timer(const Duration(milliseconds: 300), () => unawaited(_quote()));
  }

  void _selectService(int? id) {
    _basisDebounce?.cancel();
    _basisType = null;
    _basis.clear();
    setState(() => _serviceId = id);
    unawaited(_quote());
  }
  final _house = TextEditingController();
  final _notes = TextEditingController();
  final _coupon = TextEditingController();
  final _cName = TextEditingController();
  final _cPhone = TextEditingController();
  int _quoteGeneration = 0;
  Timer? _quoteExpiry;
  String? _quotedCoupon;
  Stopwatch? _quoteAge;

  bool get _quoteReady {
    final preview = _preview;
    if (preview == null) return false;
    final validity = preview.quoteValidSeconds;
    return validity == null || (_quoteAge?.elapsed ?? Duration.zero) < Duration(seconds: validity);
  }
  bool _later = false,
      _urgent = false,
      _other = false,
      _busy = false,
      _quoting = false;
  DateTime? _when;
  PricePreview? _preview;
  String? _previewError;
  SavedAddress? _saved;
  final _photos = <XFile>[];
  int _photoLimit = 0;
  int _videoLimit = 0;
  int _photoMb = 5;
  int _videoMb = 25;
  int _videoSeconds = 30;
  bool _webp = false;
  int get _videoCount => _photos.where((file) => _photoContentType(file) == 'video/mp4').length;
  int get _photoCount => _photos.length - _videoCount;
  int _uploadedPhotos = 0;
  CancelToken? _uploadCancel;

  @override
  void initState() {
    super.initState();
    _serviceId = widget.serviceId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _quote();
      if (mounted) _loadPhotoLimit();
    });
  }

  @override
  void dispose() {
    _quoteExpiry?.cancel();
    _basisDebounce?.cancel();
    _basis.dispose();
    _uploadCancel?.cancel();
    for (final c in [_house, _notes, _coupon, _cName, _cPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _quote() async {
    if (!mounted) return;
    _quoteExpiry?.cancel();
    final generation = ++_quoteGeneration;
    final started = Stopwatch()..start();
    _quoteAge = started;
    final coupon = _coupon.text.trim();
    final pin = ref.read(serviceLocationProvider).location;
    setState(() {
      _quoting = true;
      _preview = null;
      _previewError = null;
    });
    try {
      if (_basisType == 'HOURLY' && _basis.text.trim().isNotEmpty && _requestedMinutes == null) {
        setState(() => _previewError = context.tr('pricing.invalid'));
        return;
      }
      final p = await ref
          .read(bookingRepositoryProvider)
          .preview(
            providerId: widget.providerId,
            serviceId: _serviceId,
            coupon: coupon,
            requestedMinutes: _requestedMinutes,
            requestedQuantity: _requestedQuantity,
            latitude: pin?.lat, longitude: pin?.lng,
          );
      if (mounted && generation == _quoteGeneration) {
        final validity = p.quoteValidSeconds;
        if (validity != null) {
          _quoteExpiry = Timer(Duration(seconds: validity) - started.elapsed, () {
            if (mounted && generation == _quoteGeneration) unawaited(_quote());
          });
        }
        setState(() {
          _quotedCoupon = coupon;
          _preview = p;
        });
      }
    } catch (e) {
      if (mounted && generation == _quoteGeneration) {
        setState(() => _previewError = errorMessage(context, e));
      }
    } finally {
      if (mounted && generation == _quoteGeneration) {
        setState(() => _quoting = false);
      }
    }
  }

  Future<void> _loadPhotoLimit() async {
    try {
      final limit = await ref
          .read(bookingRepositoryProvider)
          .bookingAttachmentLimits();
      if (mounted) {
        setState(() {
          _photoLimit = toInt(limit['maxPhotos']) ?? 0;
          _videoLimit = toInt(limit['maxVideos']) ?? 0;
          _photoMb = toInt(limit['photoMb']) ?? 5;
          _videoMb = toInt(limit['videoMb']) ?? 25;
          _videoSeconds = toInt(limit['videoSeconds']) ?? 30;
          _webp = toBool(limit['webp']);
        });
      }
    } catch (_) {
      // Checkout remains available if the optional photo service is offline.
    }
  }

  Future<void> _pickPhotos({required bool camera}) async {
    try {
      final picker = ImagePicker();
      final List<XFile> picks;
      final remaining = _photoLimit - _photoCount;
      if (camera || remaining == 1) {
        final photo = await picker.pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 85,
        );
        picks = photo == null ? [] : [photo];
      } else {
        picks = await picker.pickMultiImage(
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 85,
          limit: remaining,
        );
      }
      if (!mounted || picks.isEmpty) return;
      if (_photoCount + picks.length > _photoLimit) {
        showSnack(context, context.tr('photo.limit'), error: true);
        return;
      }
      for (final photo in picks) {
        if (_photoContentType(photo) == null ||
            await photo.length() > _photoMb * 1024 * 1024) {
          if (mounted) {
            showSnack(context, context.tr('photo.format'), error: true);
          }
          return;
        }
      }
      if (mounted) setState(() => _photos.addAll(picks));
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    if (_busy || _videoCount >= _videoLimit) return;
    try {
      final video = await ImagePicker().pickVideo(source: source,
        maxDuration: Duration(seconds: _videoSeconds));
      if (!mounted || video == null) return;
      if (_photoContentType(video) != 'video/mp4' || await video.length() > _videoMb * 1024 * 1024) {
        if (mounted) showSnack(context, context.tr('video.format'), error: true);
        return;
      }
      if (mounted && _videoCount < _videoLimit) setState(() => _photos.add(video));
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  String? _photoContentType(XFile photo) {
    final name = photo.name.toLowerCase();
    if (name.endsWith('.mp4')) return 'video/mp4';
    if (_webp && name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    return null;
  }

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(hours: 2)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 2))),
    );
    if (t == null) return;
    final dt = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (dt.isBefore(now)) {
      if (mounted) showSnack(context, 'Choose a future time', error: true);
      return;
    }
    setState(() => _when = dt);
  }

  Future<void> _chooseAddress() async {
    // autoDispose provider is not watched here, so await it instead of reading a (usually empty) cached value.
    List<SavedAddress> saved = const [];
    try {
      saved = await ref.read(savedAddressesProvider.future);
    } catch (_) {}
    if (!mounted) return;
    final choice = await showModalBottomSheet<Object>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: Text(context.tr('loc.map')),
              onTap: () => Navigator.pop(ctx, 'map'),
            ),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(context.tr('loc.current')),
              onTap: () => Navigator.pop(ctx, 'gps'),
            ),
            for (final a in saved.where((a) => a.latitude != null))
              ListTile(
                leading: const Icon(Icons.bookmark_outline),
                title: Text(
                  a.customLabel ?? context.tr('addr.label.${a.label}'),
                ),
                subtitle: Text(
                  a.fullText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(ctx, a),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final ctrl = ref.read(serviceLocationProvider.notifier);
    if (choice == 'gps') {
      setState(() => _saved = null);
      await ctrl.detect();
    } else if (choice == 'map') {
      final r = await context.push<PickedLocation>('/c/address/pick');
      if (r != null) {
        setState(() => _saved = null);
        await ctrl.pick(r.lat, r.lng, source: 'MAP');
      }
    } else if (choice is SavedAddress) {
      setState(() {
        _saved = choice;
        _house.text = choice.houseNo ?? '';
        if (choice.contactName != null && _cName.text.isEmpty) {
          _cName.text = choice.contactName!;
        }
        if (choice.partnerInstructions != null && _notes.text.isEmpty) {
          _notes.text = choice.partnerInstructions!;
        }
      });
      await ctrl.useSaved(choice);
    }
  }

  Future<void> _place(Partner p) async {
    final preview = _preview;
    if (_busy || preview == null || !_quoteReady) return;
    final serviceId = _serviceId;
    final requestedMinutes = _requestedMinutes;
    final requestedQuantity = _requestedQuantity;
    final coupon = preview.couponApplied ? _quotedCoupon : null;
    final loc = ref.read(serviceLocationProvider).location;
    if (loc == null) {
      showSnack(context, context.tr('home.setLocation'), error: true);
      return;
    }
    if (loc.serviceable == false) {
      showSnack(context, context.tr('loc.notServiceable'), error: true);
      return;
    }
    if (!_form.currentState!.validate()) return;
    if (_later && _when == null) {
      showSnack(context, context.tr('co.later'), error: true);
      return;
    }
    final base =
        loc.address ??
        _saved?.addressLine ??
        '${loc.lat.toStringAsFixed(5)}, ${loc.lng.toStringAsFixed(5)}';
    final addr = [
      if (_house.text.trim().isNotEmpty) _house.text.trim(),
      base,
    ].join(', ');
    final g = loc.place;
    final repo = ref.read(bookingRepositoryProvider);
    final draftIds = <String>[];
    var bookingAttempted = false;
    setState(() => _busy = true);
    try {
      if (_photos.isNotEmpty) {
        final cancel = CancelToken();
        setState(() {
          _uploadCancel = cancel;
          _uploadedPhotos = 0;
        });
        for (final photo in _photos) {
          final bytes = await photo.readAsBytes();
          if (!mounted || cancel.isCancelled) return;
          final id = await repo.uploadPhoto(
            photo.name,
            bytes,
            _photoContentType(photo)!,
            cancel,
          );
          draftIds.add(id);
          if (!mounted || cancel.isCancelled) return;
          setState(() => _uploadedPhotos = draftIds.length);
        }
        setState(() => _uploadCancel = null);
      }
      bookingAttempted = true;
      final b = await repo.create(
        CreateBookingRequest(
          providerId: widget.providerId,
          serviceId: serviceId,
          quoteToken: preview.quoteToken,
          requestedMinutes: requestedMinutes,
          requestedQuantity: requestedQuantity,
          serviceAddress: addr.length > 500 ? addr.substring(0, 500) : addr,
          description: _notes.text,
          scheduledAt: _later ? _when : null,
          urgent: _urgent,
          couponCode: coupon,
          contactName: _other ? _cName.text : null,
          contactPhone: _other
              ? Validators.normalizeMobile(_cPhone.text)
              : null,
          forSomeoneElse: _other,
          latitude: loc.lat,
          longitude: loc.lng,
          label: _saved?.label,
          landmark: _saved?.landmark,
          locality: g?.locality,
          city: g?.city ?? g?.cityName,
          district: g?.district,
          state: g?.state,
          pincode: g?.pincode,
          sourceAddressId: _saved?.id,
          photoDraftIds: draftIds,
        ),
      );
      if (!mounted) return;
      ref.invalidate(myBookingsProvider);
      showSnack(context, context.tr('co.placed'));
      context.go('/c/booking/${b.id}');
    } on ApiException catch (e) {
      if (!mounted || e.kind == ApiErrorKind.cancelled) return;
      if (bookingAttempted &&
          (e.kind == ApiErrorKind.serverTimeout ||
              e.kind == ApiErrorKind.connectTimeout)) {
        // The booking may have been created even though the reply was lost. Never auto-retry: send the user to check.
        ref.invalidate(myBookingsProvider);
        showSnack(
          context,
          'We could not confirm your booking. Please check My bookings before trying again.',
          error: true,
        );
        context.go('/c/bookings');
      } else {
        if (e.statusCode == 409) {
          bookingAttempted = false;
          unawaited(_quote());
        }
        if (mounted) showError(context, e);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (!bookingAttempted) {
        await Future.wait(
          draftIds.map((id) => repo.discardPhoto(id).catchError((_) {})),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _uploadCancel = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(providerDetailProvider(widget.providerId));
    final loc = ref.watch(serviceLocationProvider).location;
    ref.listen(serviceLocationProvider.select((value) => (value.location?.lat, value.location?.lng)),
      (before, after) { if (before != after) unawaited(_quote()); });
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('co.title'))),
      body: provider.when(
        loading: () => const SkeletonList(count: 4),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () =>
              ref.invalidate(providerDetailProvider(widget.providerId)),
        ),
        data: (p) => Column(
          children: [
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Card(
                      child: ListTile(
                        leading: SharedPartnerImage(
                          url: p.raw['photo_url']?.toString(),
                          size: 46,
                          fallback: p.avatarIndex > 0
                              ? PartnerAvatar(index: p.avatarIndex, size: 46)
                              : EmojiAvatar(p.avatarEmoji, size: 46),
                        ),
                        title: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(context.catalog(p.raw, 'category') ?? ''),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('co.service'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_serviceId != null)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _selectService(null),
                        child: Text(context.tr('co.generalVisit')),
                      ),
                    RadioGroup<int>(
                      groupValue: _serviceId,
                      onChanged: (id) { if (!_busy) _selectService(id); },
                      child: Column(
                        children: [
                          for (final service in p.services)
                            RadioListTile<int>(
                              value: service.id,
                              title: Text(context.catalog(service.raw, 'name') ?? ''),
                              subtitle: Text('${rupees(service.price)}${serviceRateSuffix(service.raw, context.tr('pricing.hour'), context.tr('pricing.unit'), context.tr('inspection.fee'))}'),
                              contentPadding: EdgeInsets.zero,
                            ),
                        ],
                      ),
                    ),
                    for (final service in p.services)
                      if (service.id == _serviceId && (service.raw['pricing_type'] == 'HOURLY' ||
                          service.raw['pricing_type'] == 'UNIT_BASED'))
                        TextField(
                          controller: _basis,
                          enabled: !_busy,
                          keyboardType: TextInputType.numberWithOptions(decimal: service.raw['pricing_type'] == 'UNIT_BASED'),
                          decoration: InputDecoration(labelText: context.tr(
                            service.raw['pricing_type'] == 'HOURLY' ? 'pricing.requestMinutes' : 'pricing.requestQuantity')),
                          onChanged: (_) => _changeBasis(service.raw['pricing_type'] as String),
                        ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('co.address'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.location_on_rounded,
                          color: Brand.blue,
                        ),
                        title: Text(
                          loc?.title ?? context.tr('home.setLocation'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: loc?.address == null
                            ? null
                            : Text(
                                loc!.address!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                        trailing: TextButton(
                          onPressed: _chooseAddress,
                          child: Text(context.tr('login.switch')),
                        ),
                      ),
                    ),
                    if (loc?.serviceable == false)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          context.tr('loc.notServiceable'),
                          style: const TextStyle(
                            color: Brand.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _house,
                      decoration: InputDecoration(
                        labelText: context.tr('co.details'),
                      ),
                      maxLength: 120,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr('co.when'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        for (final later in [false, true])
                          ChoiceChip(
                            label: Text(
                              context.tr(later ? 'co.later' : 'co.now'),
                            ),
                            selected: _later == later,
                            onSelected: (_) => setState(() => _later = later),
                          ),
                      ],
                    ),
                    if (_later)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event),
                        title: Text(
                          _when == null
                              ? context.tr('co.later')
                              : _when.toString().substring(0, 16),
                        ),
                        onTap: _pickWhen,
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _urgent,
                      onChanged: (v) => setState(() => _urgent = v),
                      title: Text(context.tr('co.urgent')),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _other,
                      onChanged: (v) => setState(() => _other = v),
                      title: Text(context.tr('co.forOther')),
                    ),
                    if (_other) ...[
                      TextFormField(
                        controller: _cName,
                        decoration: InputDecoration(
                          labelText: context.tr('co.contactName'),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? context.tr('v.required')
                            : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _cPhone,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: context.tr('co.contactPhone'),
                        ),
                        validator: (v) => Validators.mobile(v) == null
                            ? null
                            : context.tr('v.mobile'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_photoLimit > 0 || _videoLimit > 0) ...[
                      Text(context.tr('photo.optional')),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (_videoLimit > 0)
                            for (final (source, label) in [
                              (ImageSource.camera, 'video.record'),
                              (ImageSource.gallery, 'video.select'),
                            ])
                              OutlinedButton.icon(
                                onPressed: _busy || _videoCount >= _videoLimit
                                    ? null : () => _pickVideo(source),
                                icon: const Icon(Icons.videocam_outlined),
                                label: Text(context.tr(label)),
                              ),
                          OutlinedButton.icon(
                            onPressed: _busy || _photoCount >= _photoLimit
                                ? null
                                : () => _pickPhotos(camera: true),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: Text(context.tr('photo.camera')),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy || _photoCount >= _photoLimit
                                ? null
                                : () => _pickPhotos(camera: false),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(context.tr('photo.gallery')),
                          ),
                        ],
                      ),
                      for (final photo in _photos)
                        ListTile(
                          leading: _photoContentType(photo) == 'video/mp4'
                              ? const Icon(Icons.movie_outlined)
                              : Image.file(
                            File(photo.path),
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            cacheWidth: 96,
                          ),
                          title: Text(
                            '${context.tr(_photoContentType(photo) == 'video/mp4' ? 'work.video' : 'work.photo')} ${_photos.indexOf(photo) + 1}',
                          ),
                          trailing: IconButton(
                            tooltip: context.tr('photo.remove'),
                            onPressed: _busy
                                ? null
                                : () => setState(() => _photos.remove(photo)),
                            icon: const Icon(Icons.close),
                          ),
                        ),
                      if (_uploadCancel != null) ...[
                        LinearProgressIndicator(
                          value: _uploadedPhotos / _photos.length,
                        ),
                        TextButton(
                          onPressed: () => _uploadCancel?.cancel(),
                          child: Text(context.tr('photo.cancel')),
                        ),
                      ],
                    ],
                    TextFormField(
                      controller: _notes,
                      maxLines: 2,
                      maxLength: 300,
                      decoration: InputDecoration(
                        labelText: context.tr('co.notes'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _coupon,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              labelText: context.tr('co.coupon'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 96,
                          child: FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52),
                            ),
                            onPressed: _busy || _quoting ? null : _quote,
                            child: Text(context.tr('co.apply')),
                          ),
                        ),
                      ],
                    ),
                    if (_preview != null && _coupon.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _preview!.couponMessage,
                          style: TextStyle(
                            color: _preview!.couponApplied
                                ? Brand.green
                                : Brand.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('co.price'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_previewError != null)
                      Text(
                        _previewError!,
                        style: const TextStyle(color: Brand.red),
                      ),
                    if (_quoting && _preview == null)
                      const SkeletonBox(height: 110),
                    if (_preview != null) _PriceBox(p: _preview!),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('co.payNote'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: BusyButton(
                  label:
                      '${context.tr('co.place')}${_preview == null ? '' : ' · ${rupees(_preview!.total)}'}',
                  busy: _busy,
                  onPressed: _busy || !_quoteReady ? null : () => _place(p),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceBox extends StatelessWidget {
  const _PriceBox({required this.p});
  final PricePreview p;
  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  k,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                    fontSize: bold ? 16 : 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  v,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                    fontSize: bold ? 16 : 14,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Brand.radius),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        children: [
          if (p.pricingBasis['type'] == 'HOURLY')
            row(context.tr('pricing.basis'),
              '${rupees(p.pricingBasis['rate'])} / ${context.tr('pricing.hour')} · ${p.pricingBasis['minutes']} ${context.tr('pricing.minutes')}'),
          if (p.pricingBasis['type'] == 'UNIT_BASED')
            row(context.tr('pricing.basis'),
              '${rupees(p.pricingBasis['rate'])} / ${p.pricingBasis['unit']} × ${p.pricingBasis['quantity']}'),
          if (p.taxTreatment == 'INCLUSIVE') Text(context.tr('pricing.inclusiveTax')),
          if (p.locationPolicy['materialsIncluded'] == true) Text(context.tr('pricing.materialsIncluded')),
          for (final key in ['included', 'excluded'])
            if ((p.locationPolicy['$key${Localizations.localeOf(context).languageCode == 'hi' ? 'Hi' : 'En'}'] ??
                p.locationPolicy['${key}En']) case final String text)
              Text('${context.tr('pricing.$key')} · $text'),
          if (p.inspectionPolicy.isNotEmpty) ...[
            row(context.tr('inspection.fee'), rupees(p.service)),
            Text(context.tr(p.inspectionPolicy['feePolicy'] == 'CREDIT_ON_APPROVAL' ? 'inspection.creditPolicy' : 'inspection.separate')),
            for (final key in ['included', 'excluded'])
              if ((p.inspectionPolicy['$key${Localizations.localeOf(context).languageCode == 'hi' ? 'Hi' : 'En'}'] ??
                  p.inspectionPolicy['${key}En']) case final String text) Text(text),
          ] else row(context.tr('co.serviceAmount'), rupees(p.service)),
          if (p.visitFee > 0) row(context.tr('co.visit'), rupees(p.visitFee)),
          if (p.tax > 0) row(context.tr('co.tax'), rupees(p.tax)),
          if (p.discount > 0)
            row(
              context.tr('co.discount'),
              '- ${rupees(p.discount)}',
              color: Brand.green,
            ),
          const Divider(),
          row(context.tr('co.total'), rupees(p.total), bold: true),
        ],
      ),
    );
  }
}
