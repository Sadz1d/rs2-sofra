import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const primary = Color(0xFFD4572B);
  static const dark = Color(0xFF221F1B);
  static const background = Color(0xFFF6F3EE);
  static const surface = Colors.white;
  static const danger = Color(0xFFB3261E);
  static const success = Color(0xFF2E7D32);

  /// Sekundarni tekst (podnaslovi, vremena) i obrub kartica - izvedeni iz tamne boje, ne nove boje.
  static const muted = Color(0xFF7A736B);
  static const border = Color(0x1A221F1B);
  static const primarySoft = Color(0xFFFBE7DF);
}

/// Poppins za naslove (display/headline/title), Inter za tekst (body/label) -
/// oba su lokalni asseti u assets/fonts/, bez mreznog fetch-a pri pokretanju.
class AppFonts {
  const AppFonts._();

  static const heading = 'Poppins';
  static const body = 'Inter';
}

/// Zajednicki razmaci i radijusi - ekrani ih koriste umjesto vlastitih brojeva.
class AppSpacing {
  const AppSpacing._();

  static const double screenInset = 20;
  static const double section = 16;
  static const double gap = 12;
  static const EdgeInsets screen = EdgeInsets.symmetric(horizontal: screenInset, vertical: section);
}

class AppRadius {
  const AppRadius._();

  static const double control = 12;
  static const double card = 16;
  static const double pill = 999;
}

/// Jedan ThemeData za cijelu aplikaciju - ekrani ne definisu vlastite boje ni stilove.
class AppTheme {
  const AppTheme._();

  /// Stil teksta dugmadi: ButtonStyle.textStyle zamjenjuje (ne nasljedjuje) temu, pa porodicu fonta treba navesti.
  static const _buttonText = TextStyle(fontFamily: AppFonts.body, fontWeight: FontWeight.w600, fontSize: 15);

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: Brightness.light).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.dark,
      error: AppColors.danger,
      outline: AppColors.muted,
      outlineVariant: AppColors.border,
    );

    final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control));
    const controlPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
    OutlineInputBorder inputBorder(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      borderSide: BorderSide(color: color, width: width),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: AppFonts.body,
      textTheme: _textTheme(),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.dark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontFamily: AppFonts.heading,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AppColors.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
          disabledForegroundColor: Colors.white,
          padding: controlPadding,
          shape: controlShape,
          textStyle: _buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.dark,
          side: const BorderSide(color: Color(0x33221F1B)),
          padding: controlPadding,
          shape: controlShape,
          textStyle: _buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: _buttonText),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: inputBorder(const Color(0x33221F1B)),
        enabledBorder: inputBorder(const Color(0x33221F1B)),
        focusedBorder: inputBorder(AppColors.primary, 1.5),
        errorBorder: inputBorder(AppColors.danger),
        focusedErrorBorder: inputBorder(AppColors.danger, 1.5),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        errorMaxLines: 3,
        helperMaxLines: 3,
        hintStyle: const TextStyle(color: AppColors.muted),
        prefixIconColor: AppColors.muted,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.dark,
        side: const BorderSide(color: AppColors.border),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(color: AppColors.dark, fontWeight: FontWeight.w500),
        secondaryLabelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        checkmarkColor: Colors.white,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.dark,
        contentTextStyle: const TextStyle(color: Colors.white, fontFamily: AppFonts.body),
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
    );
  }

  static TextTheme _textTheme() {
    final base = Typography.blackMountainView
        .apply(bodyColor: AppColors.dark, displayColor: AppColors.dark)
        .apply(fontFamily: AppFonts.body);

    TextStyle? heading(TextStyle? style, FontWeight weight) =>
        style?.copyWith(fontFamily: AppFonts.heading, fontWeight: weight);

    return base.copyWith(
      displayLarge: heading(base.displayLarge, FontWeight.w600),
      displayMedium: heading(base.displayMedium, FontWeight.w600),
      displaySmall: heading(base.displaySmall, FontWeight.w600),
      headlineLarge: heading(base.headlineLarge, FontWeight.w600),
      headlineMedium: heading(base.headlineMedium, FontWeight.w600),
      headlineSmall: heading(base.headlineSmall, FontWeight.w600),
      titleLarge: heading(base.titleLarge, FontWeight.w600),
      titleMedium: heading(base.titleMedium, FontWeight.w500),
      titleSmall: heading(base.titleSmall, FontWeight.w500),
    );
  }
}
