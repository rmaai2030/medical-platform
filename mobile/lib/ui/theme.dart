import 'package:flutter/material.dart';

/// Calm medical colors, large text and large touch targets,
/// for people who are not used to apps and for small mid-range phones.
class AppTheme {
  static const seed = Color(0xFF0E7C86); // teal
  static const brand = Color(0xFF0B6E77);
  static const brandDark = Color(0xFF07525A);
  static const bg = Color(0xFFF2F5F7);
  static const ink = Color(0xFF15282B);
  static const line = Color(0xFFE3E9EC);

  /// Soft shadow used on cards and tiles.
  static const shadow = [BoxShadow(color: Color(0x14102A2E), blurRadius: 18, offset: Offset(0, 6))];

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light).copyWith(
      primary: brand,
      surface: Colors.white,
      onSurface: ink,
      outlineVariant: line,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Cairo');
    final text = base.textTheme.apply(bodyColor: ink, displayColor: ink, fontFamily: 'Cairo');
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        bodySmall: text.bodySmall?.copyWith(color: const Color(0xFF5E7175), height: 1.5),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: ink,
        titleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 19, fontWeight: FontWeight.w800, color: ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand, width: 1.6)),
        hintStyle: const TextStyle(color: Color(0xFF8A9A9E)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          backgroundColor: brand,
          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w700),
          side: const BorderSide(color: line, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shadowColor: const Color(0x22102A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: line)),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        titleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700, color: ink),
        subtitleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 13.5, color: Color(0xFF5E7175), height: 1.45),
        iconColor: brand,
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: const BorderSide(color: line),
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFD5EEF0),
        labelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, color: ink),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
          side: const WidgetStatePropertyAll(BorderSide(color: line)),
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? const Color(0xFFD5EEF0) : Colors.white),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFD5EEF0),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(fontFamily: 'Cairo', fontSize: 12.5, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600, color: s.contains(WidgetState.selected) ? brand : const Color(0xFF5E7175)),
        ),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? brand : const Color(0xFF5E7175))),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: brand,
        foregroundColor: Colors.white,
        extendedTextStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, contentTextStyle: TextStyle(fontFamily: 'Cairo')),
      dividerTheme: const DividerThemeData(color: line, space: 24),
    );
  }
}

/// On a tablet or computer screen, the app keeps a phone's width in the middle.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth <= 860) return child;
      return ColoredBox(
        color: const Color(0xFFDCE6E8),
        child: Center(
          child: Container(
            width: 480,
            decoration: const BoxDecoration(
              boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 40, offset: Offset(0, 10))],
            ),
            child: ClipRect(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(size: Size(480, c.maxHeight)),
                child: child,
              ),
            ),
          ),
        ),
      );
    });
  }
}
