import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/style_params.dart';

@immutable
class MoodPadPalette {
  const MoodPadPalette({
    required this.topColor,
    required this.midColor,
    required this.bottomColor,
    required this.leftTint,
    required this.rightTint,
    required this.accentColor,
  });

  final Color topColor;
  final Color midColor;
  final Color bottomColor;
  final Color leftTint;
  final Color rightTint;
  final Color accentColor;
}

class ToneCamTheme {
  ToneCamTheme._();

  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF1C1C1E);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF8E8E93);
  static const Color accent = Color(0xFFFFD60A);

  static const TextStyle tabularNumberStyle = TextStyle(
    color: textPrimary,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle labelStyle = TextStyle(
    color: textSecondary,
    fontSize: 10,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
  );

  static MoodPadPalette padPaletteForMood(ToneMood mood) {
    switch (mood) {
      case ToneMood.natural:
        return MoodPadPalette(
          topColor: const Color(0xFF525860),
          midColor: const Color(0xFF2A2D33),
          bottomColor: const Color(0xFF101114),
          leftTint: const Color(0xFF8E95A0).withValues(alpha: 0.10),
          rightTint: const Color(0xFFD8B888).withValues(alpha: 0.22),
          accentColor: const Color(0xFFE2A856),
        );
      case ToneMood.dramatic:
        return MoodPadPalette(
          topColor: const Color(0xFF404A5E),
          midColor: const Color(0xFF1D2230),
          bottomColor: const Color(0xFF090B12),
          leftTint: const Color(0xFF7D8FA8).withValues(alpha: 0.10),
          rightTint: const Color(0xFFD97A3E).withValues(alpha: 0.28),
          accentColor: const Color(0xFFF08A4B),
        );
      case ToneMood.warmAnalog:
        return MoodPadPalette(
          topColor: const Color(0xFF615242),
          midColor: const Color(0xFF342A21),
          bottomColor: const Color(0xFF140F0B),
          leftTint: const Color(0xFFB8A99A).withValues(alpha: 0.08),
          rightTint: const Color(0xFFE39A52).withValues(alpha: 0.30),
          accentColor: const Color(0xFFE8A65C),
        );
      case ToneMood.matte:
        return MoodPadPalette(
          topColor: const Color(0xFF666A6E),
          midColor: const Color(0xFF3C4043),
          bottomColor: const Color(0xFF1D2022),
          leftTint: const Color(0xFFC7D0CC).withValues(alpha: 0.12),
          rightTint: const Color(0xFF9AB5A8).withValues(alpha: 0.24),
          accentColor: const Color(0xFFB8CFC3),
        );
      case ToneMood.golden:
        return MoodPadPalette(
          topColor: const Color(0xFF6B5836),
          midColor: const Color(0xFF3B2E19),
          bottomColor: const Color(0xFF161008),
          leftTint: const Color(0xFFD1B98A).withValues(alpha: 0.10),
          rightTint: const Color(0xFFF5B841).withValues(alpha: 0.34),
          accentColor: const Color(0xFFF5BE4F),
        );
      case ToneMood.noir:
        return MoodPadPalette(
          topColor: const Color(0xFF5C5C5C),
          midColor: const Color(0xFF262626),
          bottomColor: const Color(0xFF080808),
          leftTint: const Color(0xFF8FA4BC).withValues(alpha: 0.14),
          rightTint: const Color(0xFFC9A87C).withValues(alpha: 0.20),
          accentColor: const Color(0xFFE5E5E5),
        );
    }
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        surface: surface,
        primary: accent,
        onPrimary: background,
        onSurface: textPrimary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surface,
        contentTextStyle: const TextStyle(color: textPrimary, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
