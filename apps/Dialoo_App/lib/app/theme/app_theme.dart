import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Dialoo brand tokens - taken 1:1 from apps/web/src/styles/global.css (:root).
class Brand {
  Brand._();
  static const blue = Color(0xFF1554D1);
  static const blueDark = Color(0xFF1045B0);
  static const blueSoft = Color(0xFFEAF1FF);
  static const orange = Color(0xFFF47A16);
  static const orangeSoft = Color(0xFFFFF1E6);
  static const ink = Color(0xFF10213B);
  static const muted = Color(0xFF64748B);
  static const line = Color(0xFFE5EAF2);
  static const bg = Color(0xFFF6F8FC);
  static const green = Color(0xFF16A34A);
  static const red = Color(0xFFDC2626);
  static const amber = Color(0xFFF79009);
  static const radius = 18.0;
}

class AppTheme {
  AppTheme._();

  static ThemeData light({String languageCode = 'en'}) {
    final hindi = languageCode == 'hi';
    final family = hindi ? 'NotoSansDevanagari' : 'Inter';
    final fallback = [hindi ? 'Inter' : 'NotoSansDevanagari', 'sans-serif'];
    final bodyHeight = hindi ? 1.5 : 1.35;
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.blue,
      primary: Brand.blue,
      secondary: Brand.orange,
      error: Brand.red,
      surface: Colors.white,
      brightness: Brightness.light,
    );
    final r = BorderRadius.circular(Brand.radius);
    return ThemeData(
      useMaterial3: true,
      fontFamily: family,
      fontFamilyFallback: fallback,
      colorScheme: scheme,
      scaffoldBackgroundColor: Brand.bg,
      dividerColor: Brand.line,
      listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 0),
          iconColor: Brand.blue,
          textColor: Brand.ink),
      textTheme: TextTheme(
        headlineSmall: TextStyle(fontWeight: FontWeight.w700, color: Brand.ink),
        titleLarge: TextStyle(fontWeight: FontWeight.w700, color: Brand.ink),
        titleMedium: TextStyle(fontWeight: FontWeight.w700, color: Brand.ink),
        bodyMedium: TextStyle(color: Brand.ink, height: bodyHeight),
        bodySmall: TextStyle(color: Brand.muted, height: bodyHeight),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Brand.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
            color: Brand.ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFamily: family,
            fontFamilyFallback: fallback),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
            borderRadius: r, side: const BorderSide(color: Brand.line)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: r,
            borderSide: const BorderSide(color: Brand.line, width: 1.5)),
        enabledBorder: OutlineInputBorder(
            borderRadius: r,
            borderSide: const BorderSide(color: Brand.line, width: 1.5)),
        focusedBorder: OutlineInputBorder(
            borderRadius: r,
            borderSide: const BorderSide(color: Brand.blue, width: 1.8)),
        errorBorder: OutlineInputBorder(
            borderRadius: r,
            borderSide: const BorderSide(color: Brand.red, width: 1.5)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: r,
            borderSide: const BorderSide(color: Brand.red, width: 1.8)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: RoundedRectangleBorder(borderRadius: r),
          textStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, fontFamily: family, fontFamilyFallback: fallback),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
          foregroundColor: Brand.blue,
          side: const BorderSide(color: Brand.blue, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: r),
          textStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, fontFamily: family, fontFamilyFallback: fallback),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              foregroundColor: Brand.blue,
              textStyle: TextStyle(fontWeight: FontWeight.w700, fontFamily: family, fontFamilyFallback: fallback))),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
            side: const BorderSide(color: Brand.line)),
        backgroundColor: Colors.white,
        selectedColor: Brand.blueSoft,
        secondarySelectedColor: Brand.blueSoft,
        checkmarkColor: Brand.blue,
        labelStyle: const TextStyle(color: const Color(0xFF17243A), fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: Brand.blue, fontWeight: FontWeight.w700),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Brand.blueSoft,
        height: 60,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? Brand.blue : Brand.muted,
            size: 24)),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color:
                  s.contains(WidgetState.selected) ? Brand.blue : Brand.muted),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      ),
      dialogTheme: DialogThemeData(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
