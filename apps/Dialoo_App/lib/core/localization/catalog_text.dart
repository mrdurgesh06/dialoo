import 'package:flutter/widgets.dart';

import '../network/json.dart';

/// Catalogue text that comes from the API (category, service and plan names, V54).
///
/// The server keeps English as the source of truth and sends an optional `<field>_hi`
/// value that an Admin entered. In Hindi the Hindi value is shown when present; otherwise,
/// and always in English, the English value is shown, so a label is never left empty.
String? catalogText(JsonMap raw, String field, {required bool hindi}) {
  final english = toStr(raw[field]);
  if (!hindi) return english;
  final value = toStr(raw['${field}_hi'])?.trim();
  return value == null || value.isEmpty ? english : value;
}

extension CatalogTextX on BuildContext {
  bool get isHindi => Localizations.localeOf(this).languageCode == 'hi';

  /// See [catalogText].
  String? catalog(JsonMap raw, String field) => catalogText(raw, field, hindi: isHindi);
}
