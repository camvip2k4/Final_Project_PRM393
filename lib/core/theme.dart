import 'package:material_ui/material_ui.dart';

import 'models.dart';

class HolaTheme {
  HolaTheme._();

  static const Color primaryLight = Color(0xFFD9481E);
  static const Color secondaryLight = Color(0xFFF59E0B);
  static const Color scaffoldLight = Color(0xFFFBF8F5);
  static const Color cardBorderLight = Color(0xFFECE5DE);

  static const Color primaryDark = Color(0xFFFF7A52);
  static const Color scaffoldDark = Color(0xFF141210);
  static const Color cardDark = Color(0xFF1F1B18);
  static const Color cardBorderDark = Color(0xFF332C27);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryLight,
      primary: primaryLight,
      secondary: secondaryLight,
      brightness: Brightness.light,
    ).copyWith(
      surface: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF9F4EF),
      surfaceContainer: const Color(0xFFF4EDE6),
      surfaceContainerHigh: const Color(0xFFEDE3D9),
      surfaceContainerHighest: const Color(0xFFE6D9CC),
      outlineVariant: cardBorderLight,
    );
    return _base(scheme, scaffoldLight, Colors.white, cardBorderLight);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryDark,
      primary: primaryDark,
      secondary: secondaryLight,
      brightness: Brightness.dark,
    ).copyWith(
      surface: cardDark,
      surfaceContainerLowest: const Color(0xFF191614),
      surfaceContainerLow: const Color(0xFF211D1A),
      surfaceContainer: const Color(0xFF27221E),
      surfaceContainerHigh: const Color(0xFF312A25),
      surfaceContainerHighest: const Color(0xFF3C342E),
      outlineVariant: cardBorderDark,
    );
    return _base(scheme, scaffoldDark, cardDark, cardBorderDark);
  }

  static ThemeData _base(
    ColorScheme scheme,
    Color scaffoldBg,
    Color cardColor,
    Color borderColor,
  ) {
    final isLight = scheme.brightness == Brightness.light;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        backgroundColor: scaffoldBg,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? Colors.white : const Color(0xFF25201C),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: borderColor),
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        height: 70,
        backgroundColor: isLight ? Colors.white : const Color(0xFF1A1715),
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            size: 24,
          );
        }),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
    );
  }

  static ({Color start, Color end, Color iconColor, IconData icon})
  categoryVisual(String? text) {
    final normalized = normalizeSearch(text ?? '');
    if (normalized.contains('lau') || normalized.contains('nuong') || normalized.contains('bbq')) {
      return (
        start: const Color(0xFFFFE4D6),
        end: const Color(0xFFFCC8B2),
        iconColor: const Color(0xFFC23B13),
        icon: Icons.local_fire_department_rounded,
      );
    }
    if (normalized.contains('pho') || normalized.contains('bun') || normalized.contains('mi')) {
      return (
        start: const Color(0xFFFFF0D4),
        end: const Color(0xFFFDE0A8),
        iconColor: const Color(0xFFB45309),
        icon: Icons.ramen_dining_rounded,
      );
    }
    if (normalized.contains('ca phe') || normalized.contains('cafe') || normalized.contains('coffee')) {
      return (
        start: const Color(0xFFEFE3D8),
        end: const Color(0xFFDDC5B0),
        iconColor: const Color(0xFF6F4229),
        icon: Icons.local_cafe_rounded,
      );
    }
    if (normalized.contains('tra sua') || normalized.contains('mixue') || normalized.contains('kem')) {
      return (
        start: const Color(0xFFFCE7F3),
        end: const Color(0xFFFBCFE8),
        iconColor: const Color(0xFFBE185D),
        icon: Icons.emoji_food_beverage_rounded,
      );
    }
    if (normalized.contains('banh mi') || normalized.contains('banh')) {
      return (
        start: const Color(0xFFFEF3C7),
        end: const Color(0xFFFDE68A),
        iconColor: const Color(0xFFB45309),
        icon: Icons.bakery_dining_rounded,
      );
    }
    if (normalized.contains('chay')) {
      return (
        start: const Color(0xFFDCFCE7),
        end: const Color(0xFFBBF7D0),
        iconColor: const Color(0xFF15803D),
        icon: Icons.eco_rounded,
      );
    }
    if (normalized.contains('nuoc ep') || normalized.contains('smoothie') || normalized.contains('sinh to')) {
      return (
        start: const Color(0xFFE0F2FE),
        end: const Color(0xFFBAE6FD),
        iconColor: const Color(0xFF0369A1),
        icon: Icons.local_bar_rounded,
      );
    }
    if (normalized.contains('nhanh') || normalized.contains('burger') || normalized.contains('ga ran') || normalized.contains('chicken')) {
      return (
        start: const Color(0xFFFFEDD5),
        end: const Color(0xFFFED7AA),
        iconColor: const Color(0xFFC2410C),
        icon: Icons.fastfood_rounded,
      );
    }
    if (normalized.contains('com')) {
      return (
        start: const Color(0xFFFFEDE2),
        end: const Color(0xFFFED7C3),
        iconColor: const Color(0xFFD9481E),
        icon: Icons.rice_bowl_rounded,
      );
    }
    return (
      start: const Color(0xFFFFEDE5),
      end: const Color(0xFFFBD5C5),
      iconColor: const Color(0xFFD9481E),
      icon: Icons.restaurant_rounded,
    );
  }
}
