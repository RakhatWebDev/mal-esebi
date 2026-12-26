import 'package:material_ui/material_ui.dart';

/// Colours of the prototype. There is no dark theme.
abstract final class AppColors {
  static const background = Color(0xFFF6F7F4);
  static const card = Color(0xFFFFFFFF);
  static const text = Color(0xFF14201A);
  static const muted = Color(0xFF55615A);
  static const line = Color(0xFFDCE1DA);
  static const lineStrong = Color(0xFFB9C2B8);
  static const quiet = Color(0xFFEEF1EC);

  static const accent = Color(0xFF1F6B3A);
  static const accentSoft = Color(0xFFE3F1E7);

  static const warn = Color(0xFF7A3E06);
  static const warnSoft = Color(0xFFFBE9D2);
  static const warnLine = Color(0xFFB35A00);

  static const danger = Color(0xFFA32B1C);
  static const dangerSoft = Color(0xFFFBE1DC);
}

/// No text is smaller than 16 and no button lower than 48: people use the app
/// outdoors and in gloves.
ThemeData buildTheme() {
  const body = TextStyle(fontSize: 16, height: 1.35, color: AppColors.text);
  const bold = TextStyle(
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
  const button = TextStyle(
    fontFamily: 'Inter',
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.accent).copyWith(
      primary: AppColors.accent,
      onPrimary: Colors.white,
      surface: AppColors.card,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.lineStrong,
      outlineVariant: AppColors.line,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.background,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    textTheme: TextTheme(
      displayLarge: bold.copyWith(fontSize: 44, height: 1),
      displayMedium: bold.copyWith(fontSize: 44, height: 1),
      displaySmall: bold.copyWith(fontSize: 44, height: 1),
      headlineLarge: bold.copyWith(fontSize: 28, height: 1.2),
      headlineMedium: bold.copyWith(fontSize: 28, height: 1.2),
      headlineSmall: bold.copyWith(fontSize: 26, height: 1.2),
      titleLarge: bold.copyWith(fontSize: 22),
      titleMedium: bold,
      titleSmall: bold,
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: body.copyWith(color: AppColors.muted),
      labelLarge: body.copyWith(fontWeight: FontWeight.w600),
      labelMedium: body.copyWith(fontWeight: FontWeight.w600),
      labelSmall: body,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        textStyle: button,
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        textStyle: button,
        shape: buttonShape,
        foregroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.accent, width: 1.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        textStyle: button.copyWith(fontSize: 16),
        foregroundColor: AppColors.accent,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: body.copyWith(color: AppColors.muted),
      errorStyle: body.copyWith(color: AppColors.danger),
      // Enough for the longest one in a narrow field, also when the text is
      // enlarged in the phone settings. What is cut cannot be read at all.
      hintMaxLines: 12,
      helperMaxLines: 12,
      errorMaxLines: 12,
      border: field(AppColors.lineStrong),
      enabledBorder: field(AppColors.lineStrong),
      focusedBorder: field(AppColors.accent, 2),
      errorBorder: field(AppColors.danger),
      focusedErrorBorder: field(AppColors.danger, 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: body.copyWith(
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
        color: AppColors.background,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
  );
}
