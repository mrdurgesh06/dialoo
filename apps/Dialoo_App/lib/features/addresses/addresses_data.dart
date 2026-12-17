import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/app_user.dart';

/// Backend label enum is HOME|OFFICE|FARM|SHOP|OTHER (CustomerController.AddressReq). "Work" in the UI = OFFICE.
const addressLabels = ['HOME', 'OFFICE', 'FARM', 'SHOP', 'OTHER'];

class SavedAddress {
  const SavedAddress(this.raw);
  final JsonMap raw;

  int get id => toInt(raw['id']) ?? 0;
  String get label => toStr(raw['label']) ?? 'OTHER';
  String? get customLabel => toStr(raw['custom_label']);
  String get addressLine => toStr(raw['address_line']) ?? '';
  bool get isDefault => toBool(raw['is_default']);
  double? get latitude => toDouble(raw['latitude']);
  double? get longitude => toDouble(raw['longitude']);
  String? get houseNo => toStr(raw['house_no']);
  String? get landmark => toStr(raw['landmark']);
  String? get locality => toStr(raw['locality']);
  String? get city => toStr(raw['city']);
  String? get pincode => toStr(raw['pincode']);
  String? get contactName => toStr(raw['contact_name']);
  String? get contactPhone => toStr(raw['contact_phone']);
  String? get partnerInstructions => toStr(raw['partner_instructions']);
  bool get needsConfirmation => toBool(raw['needs_confirmation']);

  String get fullText => [if (houseNo != null) houseNo, addressLine, if (landmark != null) 'Near $landmark'].join(', ');
}

/// Request body for POST/PUT /me/addresses (AddressReq). Only non-null fields are sent.
class AddressDraft {
  AddressDraft({
    this.label = 'HOME',
    this.customLabel,
    required this.addressLine,
    this.isDefault = false,
    this.latitude,
    this.longitude,
    this.placeId,
    this.houseNo,
    this.landmark,
    this.locality,
    this.city,
    this.district,
    this.state,
    this.pincode,
    this.country,
    this.contactName,
    this.contactPhone,
    this.partnerInstructions,
  });
  String label;
  String? customLabel;
  String addressLine;
  bool isDefault;
  double? latitude, longitude;
  String? placeId, houseNo, landmark, locality, city, district, state, pincode, country, contactName, contactPhone, partnerInstructions;

  JsonMap toJson() {
    final m = <String, dynamic>{
      'label': label,
      'addressLine': addressLine.trim(),
      'isDefault': isDefault,
      'latitude': latitude,
      'longitude': longitude,
      'placeId': placeId,
      'houseNo': houseNo,
      'landmark': landmark,
      'locality': locality,
      'city': city,
      'district': district,
      'state': state,
      'pincode': pincode,
      'country': country,
      'customLabel': customLabel,
      'contactName': contactName,
      'contactPhone': contactPhone,
      'partnerInstructions': partnerInstructions,
    };
    m.removeWhere((k, v) => v == null || (v is String && v.trim().isEmpty));
    return m;
  }

  factory AddressDraft.from(SavedAddress a) => AddressDraft(
        label: a.label,
        customLabel: a.customLabel,
        addressLine: a.addressLine,
        isDefault: a.isDefault,
        latitude: a.latitude,
        longitude: a.longitude,
        houseNo: a.houseNo,
        landmark: a.landmark,
        locality: a.locality,
        city: a.city,
        pincode: a.pincode,
        contactName: a.contactName,
        contactPhone: a.contactPhone,
        partnerInstructions: a.partnerInstructions,
      );
}

class AddressRepository {
  AddressRepository(this._api);
  final ApiClient _api;

  Future<List<SavedAddress>> list() async => asMapList(await _api.get('/me/addresses')).map(SavedAddress.new).toList();
  Future<int> create(AddressDraft d) async => toInt(asMap(await _api.post('/me/addresses', body: d.toJson()))['id']) ?? 0;
  Future<void> update(int id, AddressDraft d) => _api.put('/me/addresses/$id', body: d.toJson());
  Future<void> setDefault(int id) => _api.post('/me/addresses/$id/default', idempotent: true);
  Future<void> delete(int id) => _api.delete('/me/addresses/$id');
}

final addressRepositoryProvider = Provider<AddressRepository>((ref) => AddressRepository(ref.watch(apiClientProvider)));

/// Saved addresses are only available to signed-in CUSTOMER sessions (/me/** is ACTOR_CUSTOMER only).
final savedAddressesProvider = FutureProvider.autoDispose<List<SavedAddress>>((ref) async {
  final s = ref.watch(sessionProvider);
  if (!s.isAuthed || s.actor != Actor.customer) return const [];
  return ref.watch(addressRepositoryProvider).list();
});
