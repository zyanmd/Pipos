import 'package:flutter/material.dart';

/// Brand palette Moko AnimeVerse: sinema anime malam, arang keunguan #14101D/#1C1628 + amber #FFB43A + coral #FF6B6B. Beda dari Moko sosial, bubble tetap.
class AppColors {
  AppColors._();

 // ───── Brand (Amber sinema malam) ──────────────────────
  static const Color primary = Color(0xFFFFB43A);
  static const Color primaryDark = Color(0xFFE08A1E);
  static const Color primaryLight = Color(0xFF2A2140);
  static const Color accent = Color(0xFFFFB43A);
  static const Color brandGreen = Color(0xFFFFB43A);
  static const Color amber = Color(0xFFFFB43A);
  static const Color coral = Color(0xFFFF6B6B);
  /// Tinta arang keunguan pengganti hitam pekat di semua permukaan/teks.
  static const Color ink = Color(0xFF1C1628);
  static const Color ink87 = Color(0xDE1C1628);
  static const Color ink54 = Color(0x8A1C1628);
  static const Color ink45 = Color(0x731C1628);
  static const Color ink38 = Color(0x611C1628);
  static const Color ink26 = Color(0x421C1628);
  static const Color ink12 = Color(0x1F1C1628);
  /// Violet arang untuk badge tipe/genre (bukan ungu Material liar).
  static const Color violet = Color(0xFF8B7CF6);
  static const Color onPrimary = Color(0xFF1D1405);
  /// Amber gelap untuk teks/ikon amber di tema terang (kontras cukup).
  static const Color amberDeep = Color(0xFF9A620F);
  /// Biru brand MyAnimeList, hanya permukaan MAL.
  static const Color malBlue = Color(0xFF2E51A2);
  /// Tint amber 20% untuk overlay/pressed.
  static const Color primaryTint = Color(0x33FFB43A);
  /// Garis rambut pemisah di permukaan gelap/terang.
  static const Color hairlineDark = Color(0x1FFFFFFF);
  static const Color hairlineLight = Color(0x0F000000);
  static const Color hairlineLightStrong = Color(0x1F000000);

 // ── Bubble surface tokens (solid, tanpa blur) ────────────────────────────
  static const Color glassLight = Color(0xB3FFFFFF);
  static const Color glassLightStrong = Color(0xE6FFFFFF);
  static const Color glassLightBorder = Color(0x66FFFFFF);
  static const Color glassLightTint = Color(0x12FFB43A);

  static const Color glassDark = Color(0xE61C1628);
  static const Color glassDarkStrong = Color(0xF21C1628);
  static const Color glassDarkBorder = Color(0x33FFB43A);
  static const Color glassDarkTint = Color(0x14FFB43A);

  static const Color glassHighlight = Color(0x4DFFFFFF);
  static const Color glassShadow = Color(0x33000000);

 /// Amber ke coral gradient.
  static const List<Color> sakuraGradient = [
    Color(0xFFFFB43A),
    Color(0xFFFF6B6B),
  ];

 /// Sunset gradient for cover/hero overlays.
  static const List<Color> sunsetGradient = [
    Color(0xFF14101D),
    Color(0xFF1C1628),
    Color(0xFF2E2447),
  ];

 /// Dark hero gradient (for dark-mode hero overlays).
  static const List<Color> darkHeroGradient = [
    Color(0xFF14101D),
    Color(0xFF1A1426),
    Color(0xFF2A2140),
  ];

 // ───── Light Theme (kertas hangat) ─────────────
  static const Color lightBackground = Color(0xFFF7F3EC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF5EAD6);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightTextPrimary = Color(0xFF1C1628);
  static const Color lightTextSecondary = Color(0xFF4A415E);
  static const Color lightTextMuted = Color(0xFF8A7F9E);
  static const Color lightDivider = Color(0xFFE3D5BE);
  static const Color lightBorder = Color(0x1A2A2140);

 // ───── Dark Theme (arang keunguan)
  static const Color darkBackground = Color(0xFF14101D);
  static const Color darkSurface = Color(0xFF1A1426);
  /// Permukaan identitas #1C1628 (chrome melayang, sheet, nav).
  static const Color darkSurfaceRaised = Color(0xFF1C1628);
  static const Color darkSurfaceRaised80 = Color(0xCC1C1628);
  static const Color darkSurfaceRaised98 = Color(0xFA1C1628);
  static const Color darkSurfaceAlt = Color(0xFF2A2140);
  static const Color darkCard = Color(0xFF221A33);
  static const Color darkCardElevated = Color(0xFF2A2140);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFCFC4DE);
  static const Color darkTextMuted = Color(0xFF9A8FB0);
  static const Color darkDivider = Color(0xFF352A52);
  static const Color darkBorder = Color(0x26FFB43A);

 // ───── Semantic (Native iOS System Colors) ─────────────────
  static const Color success = Color(0xFF34C759);
  static const Color warning = Color(0xFFFF9F0A);
  static const Color error = Color(0xFFFF3B30);
  static const Color info = Color(0xFFFF6B6B);

 // ───── Apple iOS Semantic Aliases ──────────────────────────
  static const Color iosBlue = Color(0xFFFFB43A);
  static const Color iosRed = error;
  static const Color iosGreen = success;
  static const Color iosOrange = warning;
  static const Color iosBackgroundDark = darkBackground;
  static const Color iosBackgroundLight = lightBackground;
  static const Color iosCardDark = darkCard;
  static const Color iosCardLight = lightCard;
  static const Color iosHairlineDark = darkBorder;
  static const Color iosHairlineLight = lightBorder;
  static const Color iosTextPrimaryDark = darkTextPrimary;
  static const Color iosTextPrimaryLight = lightTextPrimary;
  static const Color iosTextSecondaryDark = darkTextSecondary;
  static const Color iosTextSecondaryLight = lightTextSecondary;
  static const Color iosTextTertiaryDark = darkTextMuted;
  static const Color iosTextTertiaryLight = lightTextMuted;

 // ───── Chat (Telegram-native bubbles) ──────────────────────
  static const Color chatBgLight = Color(0xFFF7F3EC);
  static const Color chatBgDark = Color(0xFF14101D);
  static const Color chatChromeLight = Color(0xFFFFFFFF);
  static const Color chatChromeDark = Color(0xFF1C1628);
  static const Color bubbleInLight = Color(0xFFFFFFFF);
  static const Color bubbleInDark = Color(0xFF2A2140);
  static const Color bubbleOutLight = Color(0xFFFFB43A);
  static const Color bubbleOutDark = Color(0xFF6B4210);
  static const Color bubbleTextLight = Color(0xFF1C1628);
  static const Color bubbleTextDark = Color(0xFFFFFFFF);
  static const Color bubbleOutTextLight = Color(0xFF1D1405);
  static const Color bubbleOutTextDark = Color(0xFFFFFFFF);
  static const Color bubbleMetaLight = Color(0x99000000);
  static const Color bubbleMetaDark = Color(0x8AFFFFFF);

 // ───── Helpers ────────────────────────────────────────────
  static Color withAlpha(Color c, double a) =>
      c.withValues(alpha: a.clamp(0.0, 1.0));

 /// Returns crisp high-contrast color for the active theme (White in Dark, Black in Light)
  static Color adaptive(bool isDark) =>
      isDark ? const Color(0xFFFFFFFF) : ink;

 /// Returns high-contrast text color for the active theme
  static Color adaptiveText(bool isDark) =>
      isDark ? const Color(0xFFFFFFFF) : ink;
}
