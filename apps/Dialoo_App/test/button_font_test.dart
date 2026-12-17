import 'package:dialoo/app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Button labels must use the app font, not the phone's system font (seen on a Vivo V2205:
/// "Send OTP", "Switch" and links rendered in the vendor typeface while the rest used Inter).
void main() {
  for (final lang in ['en', 'hi']) {
    test('button themes carry the app font family ($lang)', () {
      final theme = AppTheme.light(languageCode: lang);
      final family = lang == 'hi' ? 'NotoSansDevanagari' : 'Inter';
      final styles = <String, ButtonStyle?>{
        'filled': theme.filledButtonTheme.style,
        'outlined': theme.outlinedButtonTheme.style,
        'text': theme.textButtonTheme.style,
      };
      styles.forEach((name, style) {
        final text = style?.textStyle?.resolve(<WidgetState>{});
        expect(text?.fontFamily, family, reason: '$name button');
        expect(text?.fontFamilyFallback, isNotEmpty, reason: '$name button');
      });
    });
  }
}
