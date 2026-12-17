import 'package:dialoo/core/localization/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('customer media and form labels resolve in the selected locale', () {
    final english = AppStrings(const Locale('en'));
    final hindi = AppStrings(const Locale('hi'));
    expect(english.t('review.comment'), 'Review comment');
    expect(hindi.t('review.comment'), 'समीक्षा टिप्पणी');
    expect(hindi.t('video.error'), 'वीडियो नहीं चल सका।');
    expect(hindi.t('retry'), isNot(english.t('retry')));
  });
}
