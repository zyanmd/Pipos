import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import 'app_metrics.dart';

/// Modern light & dark theme with smooth bubble design and fluid transitions.
class AppTheme {
  AppTheme._();

  static ThemeData get light => _buildLight(animationsEnabled: true);
  static ThemeData get dark => _buildDark(animationsEnabled: true);

  static ThemeData buildLight({required bool animationsEnabled}) =>
      _buildLight(animationsEnabled: animationsEnabled);

  static ThemeData buildDark({required bool animationsEnabled}) =>
      _buildDark(animationsEnabled: animationsEnabled);

  static ThemeData _buildLight({bool animationsEnabled = true}) {
    final base = ThemeData.light(useMaterial3: true);
    final textTheme = _textScale(
      GoogleFonts.interTextTheme(base.textTheme),
      AppColors.lightTextPrimary,
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.lightTextSecondary,
      onSecondary: Colors.white,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightTextPrimary,
      error: AppColors.error,
      brightness: Brightness.light,
    ).copyWith(
      primaryContainer: AppColors.lightSurfaceAlt,
      onPrimaryContainer: AppColors.amberDeep,
      secondaryContainer: AppColors.lightSurfaceAlt,
      onSecondaryContainer: AppColors.ink,
      surfaceContainerHighest: AppColors.lightSurfaceAlt,
      outline: AppColors.lightBorder,
      outlineVariant: AppColors.lightDivider,
    );

    return base.copyWith(
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.lightBackground,
      canvasColor: AppColors.lightBackground,
      cardColor: AppColors.lightCard,
      dividerColor: AppColors.lightDivider,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: const Color(0x06000000),
      primaryColor: AppColors.primary,
      primaryColorDark: AppColors.primaryDark,
   // Larger, thumb-friendly chrome everywhere (iOS bubble feel).
      visualDensity: VisualDensity.comfortable,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        titleTextStyle: GoogleFonts.inter(
          color: AppColors.lightTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        iconTheme: const IconThemeData(color: AppColors.lightTextPrimary),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.amberDeep,
        unselectedLabelColor: AppColors.lightTextMuted,
        indicatorColor: AppColors.primary,
        labelStyle:
            GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle:
            GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          side: BorderSide(
            color: AppColors.ink.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        backgroundColor: Colors.white,
        selectedColor: AppColors.primary,
        secondarySelectedColor: AppColors.primary,
        checkmarkColor: AppColors.onPrimary,
        disabledColor: AppColors.lightSurfaceAlt,
        side: BorderSide(
          color: AppColors.ink.withValues(alpha: 0.08),
          width: AppMetrics.borderWidth,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        labelStyle: GoogleFonts.inter(
            fontSize: AppMetrics.compactFontSize,
            fontWeight: FontWeight.w600,
            color: AppColors.lightTextPrimary),
        secondaryLabelStyle: GoogleFonts.inter(
            fontSize: AppMetrics.compactFontSize,
            fontWeight: FontWeight.w700,
            color: AppColors.onPrimary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
          side: BorderSide(
            color: AppColors.ink.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.white,
        modalBackgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppMetrics.sheetRadius),
          ),
          side: BorderSide(
            color: AppColors.ink.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      inputDecorationTheme: _inputDecoration(true),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: const Size(64, AppMetrics.controlHeight),
          padding: AppMetrics.pillPadding,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size(64, AppMetrics.controlHeight),
          padding: AppMetrics.pillPadding,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: Colors.white,
          side: BorderSide(
            color: AppColors.ink.withValues(alpha: 0.16),
            width: AppMetrics.borderWidth,
          ),
          minimumSize: const Size(64, AppMetrics.controlHeight),
          padding: AppMetrics.pillPadding,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(44, AppMetrics.compactHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            AppMetrics.iconButtonSize,
            AppMetrics.iconButtonSize,
          ),
          padding: const EdgeInsets.all(10),
          iconSize: AppMetrics.iconSize,
          shape: const CircleBorder(),
        ),
      ),
      iconTheme:
          const IconThemeData(color: AppColors.lightTextPrimary, size: AppMetrics.iconSize),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.primary,
        textColor: AppColors.lightTextPrimary,
        minVerticalPadding: 10,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkSurfaceAlt,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        ),
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: AppColors.primary),
      switchTheme: _switchTheme(true),
      checkboxTheme: _checkboxTheme(true),
      radioTheme: _radioTheme(true),
      sliderTheme: _sliderTheme(true),
      dividerTheme: const DividerThemeData(
        color: AppColors.lightDivider,
        thickness: 0.5,
        space: 1,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: const WidgetStatePropertyAll(true),
        thickness: const WidgetStatePropertyAll(7.0),
        radius: const Radius.circular(AppMetrics.smallRadius),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged)) {
            return const Color(0x99000000);
          }
          if (states.contains(WidgetState.hovered)) {
            return const Color(0x66000000);
          }
          return const Color(0x28000000);
        }),
      ),
      cupertinoOverrideTheme: _cupertinoTheme(true),
      textSelectionTheme: _textSelectionTheme(true),
      popupMenuTheme: _popupMenuTheme(true),
      tooltipTheme: _tooltipTheme(true),
      datePickerTheme: _datePickerTheme(true),
      timePickerTheme: _timePickerTheme(true),
      dropdownMenuTheme: _dropdownMenuTheme(true),
      searchBarTheme: _searchBarTheme(true),
      searchViewTheme: _searchViewTheme(true),
      segmentedButtonTheme: _segmentedButtonTheme(true),
      navigationBarTheme: _navigationBarTheme(true),
      bottomNavigationBarTheme: _bottomNavigationBarTheme(true),
      drawerTheme: _drawerTheme(true),
      expansionTileTheme: _expansionTileTheme(true),
      badgeTheme: _badgeTheme(true),
      bannerTheme: _bannerTheme(true),
      floatingActionButtonTheme: _fabTheme(true),
      menuTheme: _menuTheme(true),
      pageTransitionsTheme: _buildPageTransitionsTheme(animationsEnabled),
    );
  }

  static ThemeData _buildDark({bool animationsEnabled = true}) {
    final base = ThemeData.dark(useMaterial3: true);
    final textTheme = _textScale(
      GoogleFonts.interTextTheme(base.textTheme),
      AppColors.darkTextPrimary,
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.darkTextSecondary,
      onSecondary: AppColors.ink,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      error: AppColors.error,
      brightness: Brightness.dark,
    ).copyWith(
      primaryContainer: AppColors.primaryLight,
      onPrimaryContainer: AppColors.primary,
      secondaryContainer: AppColors.darkSurfaceAlt,
      onSecondaryContainer: Colors.white,
      surfaceContainerHighest: AppColors.darkCardElevated,
      outline: AppColors.darkBorder,
      outlineVariant: AppColors.darkDivider,
    );

    return base.copyWith(
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.darkBackground,
      canvasColor: AppColors.darkBackground,
      cardColor: AppColors.darkCard,
      dividerColor: AppColors.darkDivider,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: const Color(0x0CFFFFFF),
      primaryColor: AppColors.primary,
      primaryColorDark: AppColors.primaryDark,
   // Larger, thumb-friendly chrome everywhere (iOS bubble feel).
      visualDensity: VisualDensity.comfortable,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        titleTextStyle: GoogleFonts.inter(
          color: AppColors.darkTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        iconTheme: const IconThemeData(color: AppColors.darkTextPrimary),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.darkTextMuted,
        indicatorColor: AppColors.primary,
        labelStyle:
            GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle:
            GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.11),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        backgroundColor: AppColors.darkCard,
        selectedColor: AppColors.primary,
        secondarySelectedColor: AppColors.primary,
        checkmarkColor: AppColors.onPrimary,
        disabledColor: AppColors.darkSurfaceAlt,
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.12),
          width: AppMetrics.borderWidth,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        labelStyle: GoogleFonts.inter(
            fontSize: AppMetrics.compactFontSize,
            fontWeight: FontWeight.w600,
            color: AppColors.darkTextPrimary),
        secondaryLabelStyle: GoogleFonts.inter(
            fontSize: AppMetrics.compactFontSize,
            fontWeight: FontWeight.w700,
            color: AppColors.onPrimary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.14),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.darkCard,
        modalBackgroundColor: AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppMetrics.sheetRadius),
          ),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.14),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      inputDecorationTheme: _inputDecoration(false),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: const Size(64, AppMetrics.controlHeight),
          padding: AppMetrics.pillPadding,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size(64, AppMetrics.controlHeight),
          padding: AppMetrics.pillPadding,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.08),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.16),
            width: AppMetrics.borderWidth,
          ),
          minimumSize: const Size(64, AppMetrics.controlHeight),
          padding: AppMetrics.pillPadding,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(44, AppMetrics.compactHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            AppMetrics.iconButtonSize,
            AppMetrics.iconButtonSize,
          ),
          padding: const EdgeInsets.all(10),
          iconSize: AppMetrics.iconSize,
          shape: const CircleBorder(),
        ),
      ),
      iconTheme:
          const IconThemeData(color: AppColors.darkTextPrimary, size: AppMetrics.iconSize),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.primary,
        textColor: AppColors.darkTextPrimary,
        minVerticalPadding: 10,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkSurfaceAlt,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: AppMetrics.borderWidth,
          ),
        ),
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: AppColors.primary),
      switchTheme: _switchTheme(false),
      checkboxTheme: _checkboxTheme(false),
      radioTheme: _radioTheme(false),
      sliderTheme: _sliderTheme(false),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkDivider,
        thickness: 0.5,
        space: 1,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: const WidgetStatePropertyAll(true),
        thickness: const WidgetStatePropertyAll(7.0),
        radius: const Radius.circular(AppMetrics.smallRadius),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged)) {
            return const Color(0xB3FFFFFF);
          }
          if (states.contains(WidgetState.hovered)) {
            return const Color(0x80FFFFFF);
          }
          return const Color(0x33FFFFFF);
        }),
      ),
      cupertinoOverrideTheme: _cupertinoTheme(false),
      textSelectionTheme: _textSelectionTheme(false),
      popupMenuTheme: _popupMenuTheme(false),
      tooltipTheme: _tooltipTheme(false),
      datePickerTheme: _datePickerTheme(false),
      timePickerTheme: _timePickerTheme(false),
      dropdownMenuTheme: _dropdownMenuTheme(false),
      searchBarTheme: _searchBarTheme(false),
      searchViewTheme: _searchViewTheme(false),
      segmentedButtonTheme: _segmentedButtonTheme(false),
      navigationBarTheme: _navigationBarTheme(false),
      bottomNavigationBarTheme: _bottomNavigationBarTheme(false),
      drawerTheme: _drawerTheme(false),
      expansionTileTheme: _expansionTileTheme(false),
      badgeTheme: _badgeTheme(false),
      bannerTheme: _bannerTheme(false),
      floatingActionButtonTheme: _fabTheme(false),
      menuTheme: _menuTheme(false),
      pageTransitionsTheme: _buildPageTransitionsTheme(animationsEnabled),
    );
  }


  /// Tema Cupertino satu identitas: dialog/action sheet/switch/search
  /// tidak lagi biru-putih bawaan iOS.
  static CupertinoThemeData _cupertinoTheme(bool light) => CupertinoThemeData(
        brightness: light ? Brightness.light : Brightness.dark,
        primaryColor: light ? AppColors.amberDeep : AppColors.primary,
        primaryContrastingColor: AppColors.onPrimary,
        scaffoldBackgroundColor:
            light ? AppColors.lightBackground : AppColors.darkBackground,
        barBackgroundColor:
            light ? AppColors.lightSurface : AppColors.darkSurfaceRaised,
        textTheme: CupertinoTextThemeData(
          primaryColor: light ? AppColors.amberDeep : AppColors.primary,
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            color: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
          ),
          actionTextStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: light ? AppColors.amberDeep : AppColors.primary,
          ),
          navTitleTextStyle: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
          ),
          navActionTextStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: light ? AppColors.amberDeep : AppColors.primary,
          ),
          pickerTextStyle: GoogleFonts.inter(
            fontSize: 16,
            color: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
          ),
          dateTimePickerTextStyle: GoogleFonts.inter(
            fontSize: 16,
            color: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
          ),
        ),
      );

  static TextSelectionThemeData _textSelectionTheme(bool light) =>
      TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primaryTint,
        selectionHandleColor: AppColors.primary,
      );

  static PopupMenuThemeData _popupMenuTheme(bool light) => PopupMenuThemeData(
        color: light ? AppColors.lightSurface : AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          side: BorderSide(
            color: light
                ? AppColors.ink.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.12),
            width: AppMetrics.borderWidth,
          ),
        ),
        textStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
        ),
      );

  static TooltipThemeData _tooltipTheme(bool light) => TooltipThemeData(
        decoration: BoxDecoration(
          color: light ? AppColors.darkSurfaceRaised : AppColors.darkCardElevated,
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
        ),
        textStyle: GoogleFonts.inter(fontSize: 12, color: Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      );

  static DatePickerThemeData _datePickerTheme(bool light) => DatePickerThemeData(
        backgroundColor: light ? AppColors.lightSurface : AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: AppColors.primary,
        headerForegroundColor: AppColors.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
        ),
        dayStyle: GoogleFonts.inter(fontSize: 14),
        weekdayStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
        yearStyle: GoogleFonts.inter(fontSize: 14),
      );

  static TimePickerThemeData _timePickerTheme(bool light) => TimePickerThemeData(
        backgroundColor: light ? AppColors.lightSurface : AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
        ),
        hourMinuteTextStyle: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w700),
        dayPeriodTextStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
        helpTextStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
      );

  static DropdownMenuThemeData _dropdownMenuTheme(bool light) =>
      DropdownMenuThemeData(
        textStyle: GoogleFonts.inter(fontSize: 15),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
              light ? AppColors.lightSurface : AppColors.darkCard),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          )),
        ),
      );

  static SearchBarThemeData _searchBarTheme(bool light) => SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(
            light ? AppColors.lightSurface : AppColors.darkSurfaceRaised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: WidgetStatePropertyAll(GoogleFonts.inter(fontSize: 15)),
        hintStyle: WidgetStatePropertyAll(GoogleFonts.inter(
          fontSize: 15,
          color: light ? AppColors.lightTextMuted : AppColors.darkTextMuted,
        )),
      );

  static SearchViewThemeData _searchViewTheme(bool light) => SearchViewThemeData(
        backgroundColor: light ? AppColors.lightBackground : AppColors.darkBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        headerTextStyle: GoogleFonts.inter(fontSize: 15),
        headerHintStyle: GoogleFonts.inter(
          fontSize: 15,
          color: light ? AppColors.lightTextMuted : AppColors.darkTextMuted,
        ),
      );

  static SegmentedButtonThemeData _segmentedButtonTheme(bool light) =>
      SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.primary
                  : (light ? AppColors.lightSurface : AppColors.darkCard)),
          foregroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.onPrimary
                  : (light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary)),
          side: WidgetStatePropertyAll(BorderSide(
            color: light
                ? AppColors.ink.withValues(alpha: 0.10)
                : Colors.white.withValues(alpha: 0.12),
            width: AppMetrics.borderWidth,
          )),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(
              GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      );

  static NavigationBarThemeData _navigationBarTheme(bool light) =>
      NavigationBarThemeData(
        backgroundColor: light ? AppColors.lightSurface : AppColors.darkSurfaceRaised,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primaryTint,
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
            GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600)),
      );

  static BottomNavigationBarThemeData _bottomNavigationBarTheme(bool light) =>
      BottomNavigationBarThemeData(
        backgroundColor: light ? AppColors.lightSurface : AppColors.darkSurfaceRaised,
        selectedItemColor: light ? AppColors.amberDeep : AppColors.primary,
        unselectedItemColor:
            light ? AppColors.lightTextMuted : AppColors.darkTextMuted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
      );

  static DrawerThemeData _drawerTheme(bool light) => DrawerThemeData(
        backgroundColor: light ? AppColors.lightBackground : AppColors.darkBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
              right: Radius.circular(AppMetrics.sheetRadius)),
        ),
      );

  static ExpansionTileThemeData _expansionTileTheme(bool light) =>
      ExpansionTileThemeData(
        backgroundColor: light ? AppColors.lightSurface : AppColors.darkCard,
        collapsedBackgroundColor:
            light ? AppColors.lightSurface : AppColors.darkCard,
        iconColor: light ? AppColors.amberDeep : AppColors.primary,
        collapsedIconColor:
            light ? AppColors.lightTextMuted : AppColors.darkTextMuted,
        textColor: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
        collapsedTextColor:
            light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        ),
      );

  static BadgeThemeData _badgeTheme(bool light) => BadgeThemeData(
        backgroundColor: AppColors.coral,
        textColor: Colors.white,
        textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700),
      );

  static MaterialBannerThemeData _bannerTheme(bool light) =>
      MaterialBannerThemeData(
        backgroundColor: light ? AppColors.lightSurfaceAlt : AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        contentTextStyle: GoogleFonts.inter(
          fontSize: 14,
          color: light ? AppColors.lightTextPrimary : AppColors.darkTextPrimary,
        ),
      );

  static FloatingActionButtonThemeData _fabTheme(bool light) =>
      FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        elevation: 0,
        shape: const CircleBorder(),
      );

  static MenuThemeData _menuTheme(bool light) => MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
              light ? AppColors.lightSurface : AppColors.darkCard),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          )),
        ),
      );

  /// Satu skala tipografi untuk semua permukaan (Inter, rata kiri, besar).
  static TextTheme _textScale(TextTheme base, Color color) {
    TextStyle st(double size, FontWeight w, [double ls = 0]) =>
        GoogleFonts.inter(fontSize: size, fontWeight: w, letterSpacing: ls, color: color);
    return base.copyWith(
      displayLarge: st(32, FontWeight.w800, -0.8),
      displayMedium: st(28, FontWeight.w800, -0.6),
      headlineLarge: st(24, FontWeight.w800, -0.5),
      headlineMedium: st(20, FontWeight.w700, -0.4),
      headlineSmall: st(18, FontWeight.w700, -0.3),
      titleLarge: st(20, FontWeight.w700, -0.4),
      titleMedium: st(16, FontWeight.w700, -0.2),
      titleSmall: st(14, FontWeight.w600),
      bodyLarge: st(16, FontWeight.w400),
      bodyMedium: st(14, FontWeight.w400),
      bodySmall: st(12, FontWeight.w400),
      labelLarge: st(15, FontWeight.w700, -0.2),
      labelMedium: st(13, FontWeight.w600),
      labelSmall: st(11, FontWeight.w600),
    );
  }

  /// Switch/checkbox/radio/slider satu gaya amber di kedua tema.
  static SwitchThemeData _switchTheme(bool light) => SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.onPrimary
                : (light ? Colors.white : AppColors.darkTextSecondary)),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.primary
                : (light ? AppColors.lightDivider : AppColors.darkSurfaceAlt)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      );

  static CheckboxThemeData _checkboxTheme(bool light) => CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.primary
                : Colors.transparent),
        checkColor: const WidgetStatePropertyAll(AppColors.onPrimary),
        side: BorderSide(
          color: light ? AppColors.lightTextMuted : AppColors.darkTextMuted,
          width: 1.4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
        ),
      );

  static RadioThemeData _radioTheme(bool light) => RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.primary
                : (light ? AppColors.lightTextMuted : AppColors.darkTextMuted)),
      );

  static SliderThemeData _sliderTheme(bool light) => SliderThemeData(
        activeTrackColor: AppColors.primary,
        inactiveTrackColor:
            light ? AppColors.lightDivider : AppColors.darkSurfaceAlt,
        thumbColor: AppColors.primary,
        overlayColor: AppColors.primaryTint,
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      );

  static PageTransitionsTheme _buildPageTransitionsTheme(
      bool animationsEnabled,) {
    if (!animationsEnabled) {
      const noAnim = _NoAnimationPageTransitionsBuilder();
      return const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: noAnim,
          TargetPlatform.iOS: noAnim,
          TargetPlatform.windows: noAnim,
          TargetPlatform.macOS: noAnim,
          TargetPlatform.linux: noAnim,
        },
      );
    }

    const mobileAnim = CupertinoPageTransitionsBuilder();
    const desktopAnim = FadeForwardsPageTransitionsBuilder();
    return const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: mobileAnim,
        TargetPlatform.iOS: mobileAnim,
        TargetPlatform.windows: desktopAnim,
        TargetPlatform.macOS: desktopAnim,
        TargetPlatform.linux: desktopAnim,
      },
    );
  }

  static InputDecorationTheme _inputDecoration(bool light) {
    final borderColor = light
        ? AppColors.ink.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.12);
    final hintColor =
        light ? AppColors.lightTextMuted : AppColors.darkTextMuted;

    return InputDecorationTheme(
      filled: false,
      hintStyle: GoogleFonts.inter(
        color: hintColor,
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      labelStyle: GoogleFonts.inter(
        color: hintColor,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: GoogleFonts.inter(
        color: light ? AppColors.amberDeep : AppColors.primary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      prefixIconConstraints: const BoxConstraints(
        minWidth: AppMetrics.controlHeight,
        minHeight: AppMetrics.controlHeight,
      ),
      suffixIconConstraints: const BoxConstraints(
        minWidth: AppMetrics.controlHeight,
        minHeight: AppMetrics.controlHeight,
      ),
   // Form tanpa kotak: garis bawah tipis ala Moko sosial.
      border: UnderlineInputBorder(
        borderSide: BorderSide(color: borderColor, width: AppMetrics.borderWidth),
      ),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: borderColor, width: AppMetrics.borderWidth),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppColors.error, width: 1.2),
      ),
      focusedErrorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppColors.error, width: 1.6),
      ),
      prefixIconColor: hintColor,
      suffixIconColor: hintColor,
      alignLabelWithHint: true,
    );
  }
}

/// Transisi instan tanpa animasi untuk mode hemat baterai.
class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
