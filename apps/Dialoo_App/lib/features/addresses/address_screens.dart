import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../app/theme/app_theme.dart';
import '../../core/location/location_service.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import 'addresses_data.dart';
import 'location_controller.dart';

class PickedLocation {
  const PickedLocation(this.lat, this.lng, this.place, this.serviceability);
  final double lat, lng;
  final GeoPlace? place;
  final bool? serviceability;
}

/// Native Google Map with a fixed centre pin: drag the map, the pin stays; reverse-geocoded via the backend.
/// Pops with a [PickedLocation]. Needs the Google Maps SDK key in the Android manifest / iOS AppDelegate (see docs/GOOGLE_MAPS_SETUP.md).
class MapPickerScreen extends ConsumerStatefulWidget {
  const MapPickerScreen({super.key, this.initial});
  final LatLng? initial;
  @override
  ConsumerState<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends ConsumerState<MapPickerScreen> {
  GoogleMapController? _map;
  LatLng _center = const LatLng(
    28.073,
    78.753,
  ); // Sahaswan - only a startup camera, replaced by GPS/selected location
  GeoPlace? _place;
  bool _resolving = false;
  Timer? _debounce;
  final _search = TextEditingController();
  List<SearchHit> _hits = const [];
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    final cur = ref.read(serviceLocationProvider).location;
    if (widget.initial != null) {
      _center = widget.initial!;
    } else if (cur != null) {
      _center = LatLng(cur.lat, cur.lng);
    } else {
      Future.microtask(_goToMe);
    }
    _resolve();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _goToMe() async {
    final r = await ref.read(locationServiceProvider).current();
    if (!mounted) return;
    if (!r.ok) {
      showSnack(
        context,
        context.tr(
          r.failure == LocationFailure.servicesOff
              ? 'loc.disabled'
              : 'loc.denied',
        ),
        error: true,
      );
      return;
    }
    final t = LatLng(r.position!.latitude, r.position!.longitude);
    await _map?.animateCamera(CameraUpdate.newLatLngZoom(t, 17));
    setState(() => _center = t);
    _resolve();
  }

  void _resolve() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() => _resolving = true);
      try {
        final p = await ref
            .read(geoRepositoryProvider)
            .reverse(_center.latitude, _center.longitude);
        if (mounted) setState(() => _place = p);
      } catch (_) {
        if (mounted) setState(() => _place = null);
      } finally {
        if (mounted) setState(() => _resolving = false);
      }
    });
  }

  void _onSearch(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () async {
      final hits = await ref.read(geoRepositoryProvider).search(q);
      if (mounted) setState(() => _hits = hits);
    });
  }

  @override
  Widget build(BuildContext context) {
    final serviceable = _place?.serviceable;
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _center, zoom: 16),
            onMapCreated: (c) => _map = c,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            onCameraMove: (p) => _center = p.target,
            onCameraIdle: _resolve,
          ),
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 40),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 46,
                  color: Brand.red,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Material(
                    elevation: 3,
                    borderRadius: BorderRadius.circular(14),
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: context.tr('loc.searchHint'),
                        prefixIcon: IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () => context.pop(),
                        ),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(() {
                                  _search.clear();
                                  _hits = const [];
                                }),
                              ),
                      ),
                    ),
                  ),
                  if (_hits.isNotEmpty)
                    Material(
                      elevation: 3,
                      borderRadius: BorderRadius.circular(14),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final h in _hits)
                              ListTile(
                                leading: const Icon(Icons.place_outlined),
                                title: Text(
                                  h.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () async {
                                  FocusScope.of(context).unfocus();
                                  setState(() {
                                    _hits = const [];
                                    _center = LatLng(h.lat, h.lng);
                                  });
                                  await _map?.animateCamera(
                                    CameraUpdate.newLatLngZoom(_center, 17),
                                  );
                                  _resolve();
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 14,
            bottom: 190,
            child: FloatingActionButton.small(
              heroTag: 'me',
              backgroundColor: Colors.white,
              foregroundColor: Brand.blue,
              onPressed: _goToMe,
              child: const Icon(Icons.my_location),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33000000), blurRadius: 16),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('addr.dragPin'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.place, color: Brand.blue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _resolving
                              ? const SkeletonBox(height: 18)
                              : Text(
                                  _place?.address ??
                                      '${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ],
                    ),
                    if (serviceable == false)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          context.tr('loc.notServiceable'),
                          style: const TextStyle(
                            color: Brand.red,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    BusyButton(
                      label: context.tr('loc.confirm'),
                      onPressed: _resolving
                          ? null
                          : () => context.pop(
                              PickedLocation(
                                _center.latitude,
                                _center.longitude,
                                _place,
                                serviceable,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final p = await context.push<PickedLocation>('/c/address/pick');
    if (p == null || !context.mounted) return;
    final saved = await context.push<bool>(
      '/c/address/edit',
      extra: AddressEditArgs(picked: p),
    );
    if (saved == true) ref.invalidate(savedAddressesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(savedAddressesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('addr.title')),
        shape: const Border(bottom: BorderSide(color: Brand.line)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: Text(context.tr('addr.add')),
      ),
      body: list.when(
        loading: () => const SkeletonList(count: 4),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(savedAddressesProvider),
        ),
        data: (items) => items.isEmpty
            ? EmptyState(
                icon: Icons.location_off_outlined,
                title: context.tr('addr.none'),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final a = items[i];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                      leading: Icon(
                        a.label == 'HOME'
                            ? Icons.home_rounded
                            : a.label == 'OFFICE'
                            ? Icons.work_rounded
                            : Icons.place_rounded,
                        color: Brand.blue,
                      ),
                      title: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            a.customLabel ??
                                context.tr('addr.label.${a.label}'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          if (a.isDefault)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Brand.blueSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                context.tr('addr.default'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Brand.blue,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        a.fullText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          final repo = ref.read(addressRepositoryProvider);
                          try {
                            if (v == 'edit') {
                              final ok = await context.push<bool>(
                                '/c/address/edit',
                                extra: AddressEditArgs(existing: a),
                              );
                              if (ok == true) {
                                ref.invalidate(savedAddressesProvider);
                              }
                              return;
                            }
                            if (v == 'delete') {
                              if (!await confirmDialog(
                                context,
                                title: context.tr('addr.delete.ask'),
                                yes: context.tr('addr.delete'),
                                danger: true,
                              )) {
                                return;
                              }
                              await repo.delete(a.id);
                            } else if (v == 'default') {
                              await repo.setDefault(a.id);
                            }
                            if (context.mounted) {
                              ref.invalidate(savedAddressesProvider);
                            }
                          } catch (e) {
                            if (context.mounted) showError(context, e);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text(context.tr('prof.edit')),
                          ),
                          if (!a.isDefault)
                            PopupMenuItem(
                              value: 'default',
                              child: Text(context.tr('addr.setDefault')),
                            ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(context.tr('addr.delete')),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class AddressEditArgs {
  const AddressEditArgs({this.existing, this.picked});
  final SavedAddress? existing;
  final PickedLocation? picked;
}

class AddressEditScreen extends ConsumerStatefulWidget {
  const AddressEditScreen({super.key, required this.args});
  final AddressEditArgs args;
  @override
  ConsumerState<AddressEditScreen> createState() => _AddressEditScreenState();
}

class _AddressEditScreenState extends ConsumerState<AddressEditScreen> {
  final _form = GlobalKey<FormState>();
  late AddressDraft _d;
  final _line = TextEditingController();
  final _house = TextEditingController();
  final _landmark = TextEditingController();
  final _pin = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.args.existing;
    final p = widget.args.picked;
    _d = ex != null
        ? AddressDraft.from(ex)
        : AddressDraft(
            addressLine: p?.place?.address ?? '',
            latitude: p?.lat,
            longitude: p?.lng,
          );
    if (ex == null && p?.place != null) {
      final g = p!.place!;
      _d
        ..placeId = g.placeId
        ..locality = g.locality
        ..city = g.city ?? g.cityName
        ..district = g.district
        ..state = g.state
        ..country = g.country
        ..pincode = g.pincode;
    }
    _line.text = _d.addressLine;
    _house.text = _d.houseNo ?? '';
    _landmark.text = _d.landmark ?? '';
    _pin.text = _d.pincode ?? '';
    _name.text = _d.contactName ?? '';
    _phone.text = _d.contactPhone ?? '';
    _notes.text = _d.partnerInstructions ?? '';
  }

  @override
  void dispose() {
    for (final c in [_line, _house, _landmark, _pin, _name, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _v(String? Function(String?) f, String? v) {
    final k = f(v);
    return k == null ? null : context.tr(k);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    _d
      ..addressLine = _line.text
      ..houseNo = _house.text
      ..landmark = _landmark.text
      ..pincode = _pin.text.trim()
      ..contactName = _name.text
      ..contactPhone = _phone.text.isEmpty
          ? null
          : Validators.normalizeMobile(_phone.text)
      ..partnerInstructions = _notes.text;
    setState(() => _busy = true);
    try {
      final repo = ref.read(addressRepositoryProvider);
      final ex = widget.args.existing;
      if (ex == null) {
        await repo.create(_d);
      } else {
        await repo.update(ex.id, _d);
      }
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        context.tr(widget.args.existing == null ? 'addr.add' : 'prof.edit'),
      ),
    ),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final l in addressLabels)
                  ChoiceChip(
                    label: Text(context.tr('addr.label.$l')),
                    selected: _d.label == l,
                    onSelected: (_) => setState(() => _d.label = l),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _line,
              maxLines: 2,
              decoration: InputDecoration(labelText: context.tr('addr.line')),
              validator: (v) => _v(Validators.required, v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _house,
              decoration: InputDecoration(labelText: context.tr('addr.house')),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _landmark,
              decoration: InputDecoration(
                labelText: context.tr('addr.landmark'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pin,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: context.tr('addr.pincode'),
              ),
              validator: (v) => _v(Validators.pincodeOptional, v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(
                labelText: context.tr('co.contactName'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: context.tr('co.contactPhone'),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? null : _v(Validators.mobile, v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 2,
              maxLength: 300,
              decoration: InputDecoration(labelText: context.tr('co.notes')),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _d.isDefault,
              onChanged: (v) => setState(() => _d.isDefault = v),
              title: Text(context.tr('addr.default')),
            ),
            const SizedBox(height: 12),
            BusyButton(
              label: context.tr('save'),
              busy: _busy,
              onPressed: _save,
            ),
          ],
        ),
      ),
    ),
  );
}
