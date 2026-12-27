import 'package:dialoo/core/localization/catalog_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Hindi catalogue text is used only in Hindi, and only when an Admin entered it', () {
    const row = {'name': 'Electrician', 'name_hi': 'इलेक्ट्रीशियन'};
    expect(catalogText(row, 'name', hindi: true), 'इलेक्ट्रीशियन');
    expect(catalogText(row, 'name', hindi: false), 'Electrician');
    expect(catalogText(const {'name': 'Plumber'}, 'name', hindi: true), 'Plumber');
    expect(catalogText(const {'name': 'Plumber', 'name_hi': '   '}, 'name', hindi: true), 'Plumber');
    expect(catalogText(const {'name': 'Plumber', 'name_hi': null}, 'name', hindi: true), 'Plumber');
    expect(catalogText(const {'plan': 'Free', 'plan_hi': ' निःशुल्क '}, 'plan', hindi: true), 'निःशुल्क');
    expect(catalogText(const <String, dynamic>{}, 'category', hindi: true), isNull);
  });
}
