/// Form validators. Return null when valid, otherwise a string key understood by AppStrings.
class Validators {
  Validators._();

  /// Indian mobile numbers: 10 digits starting 6-9 (what the OTP service accepts).
  static final RegExp _mobile = RegExp(r'^[6-9][0-9]{9}$');
  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _pin = RegExp(r'^[1-9][0-9]{5}$');

  /// Strips spaces, dashes, +91 / 91 / 0 prefixes -> bare 10 digits (or the cleaned input if it is not that shape).
  static String normalizeMobile(String input) {
    var d = input.replaceAll(RegExp(r'[\s\-()]'), '');
    if (d.startsWith('+91')) d = d.substring(3);
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return d;
  }

  static String? required(String? v) => (v == null || v.trim().isEmpty) ? 'v.required' : null;
  static String? mobile(String? v) => _mobile.hasMatch(normalizeMobile(v ?? '')) ? null : 'v.mobile';
  static String? otp(String? v) => RegExp(r'^[0-9]{6}$').hasMatch((v ?? '').trim()) ? null : 'v.otp';
  static String? startCode(String? v) => RegExp(r'^[0-9]{4}$').hasMatch((v ?? '').trim()) ? null : 'v.required';
  static String? password(String? v) => (v != null && v.length >= 8 && v.length <= 72) ? null : 'v.password';
  static String? name(String? v) => (v != null && v.trim().length >= 2 && v.trim().length <= 120) ? null : 'v.name';
  static String? optionalEmail(String? v) => (v == null || v.trim().isEmpty || _email.hasMatch(v.trim())) ? null : 'v.email';
  static String? pincodeOptional(String? v) => (v == null || v.trim().isEmpty || _pin.hasMatch(v.trim())) ? null : 'addr.v.pin';

  /// Login identifier: a 10-digit mobile or an email.
  static String? identifier(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'v.required';
    if (s.contains('@')) return _email.hasMatch(s) ? null : 'v.email';
    return _mobile.hasMatch(normalizeMobile(s)) ? null : 'v.mobile';
  }
}
