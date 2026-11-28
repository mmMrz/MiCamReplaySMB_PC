import 'package:material_ui/material_ui.dart';

/// 界面设计令牌：深色「夜间监控台」基调，薄荷绿表示可播放/激活，
/// 琥珀色表示录像与时间信息。所有页面只引用这里的常量，避免散落色值。
abstract final class AppColors {
  static const bg = Color(0xFF0A0E13);
  static const bgSoft = Color(0xFF0D131A);
  static const panel = Color(0xFF121A24);
  static const panelAlt = Color(0xFF18222F);
  static const border = Color(0xFF243244);
  static const borderStrong = Color(0xFF33465E);
  static const text = Color(0xFFE9F0F7);
  static const muted = Color(0xFF93A3B8);
  static const faint = Color(0xFF5F7189);
  static const mint = Color(0xFF5FE3C0);
  static const mintDeep = Color(0xFF0E2B26);
  static const amber = Color(0xFFF2B36B);
  static const danger = Color(0xFFFF8080);
}

abstract final class AppRadius {
  static const small = 10.0;
  static const medium = 14.0;
  static const large = 20.0;
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.mint,
    onPrimary: Color(0xFF04221C),
    primaryContainer: AppColors.mintDeep,
    onPrimaryContainer: AppColors.mint,
    secondary: AppColors.amber,
    onSecondary: Color(0xFF2A1B08),
    surface: AppColors.panel,
    onSurface: AppColors.text,
    surfaceContainerHighest: AppColors.panelAlt,
    outline: AppColors.border,
    outlineVariant: AppColors.border,
    error: AppColors.danger,
    onError: Color(0xFF2A0A0A),
    errorContainer: Color(0xFF3A1618),
    onErrorContainer: Color(0xFFFFD9D9),
  );

  const textTheme = TextTheme(
    headlineLarge: TextStyle(
      fontSize: 34,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: AppColors.text,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: AppColors.text,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    ),
    titleMedium: TextStyle(
      fontSize: 15,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    ),
    bodyLarge: TextStyle(fontSize: 14, height: 1.55, color: AppColors.text),
    bodyMedium: TextStyle(fontSize: 13, height: 1.55, color: AppColors.muted),
    bodySmall: TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted),
    labelLarge: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
    ),
    labelSmall: TextStyle(fontSize: 11, height: 1.3, color: AppColors.muted),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Microsoft YaHei UI',
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: scheme,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bgSoft,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Microsoft YaHei UI',
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.text,
      ),
      shape: Border(bottom: BorderSide(color: AppColors.border)),
    ),
    cardTheme: CardThemeData(
      color: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.large),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgSoft,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      hintStyle: const TextStyle(color: AppColors.faint, fontSize: 13),
      labelStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
      prefixIconColor: AppColors.faint,
      suffixIconColor: AppColors.faint,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        borderSide: const BorderSide(color: AppColors.mint, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.mint,
        foregroundColor: const Color(0xFF04221C),
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.border),
        minimumSize: const Size(0, 42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.mint),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.muted),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.muted,
      textColor: AppColors.text,
      subtitleTextStyle: TextStyle(fontSize: 12, color: AppColors.muted),
      contentPadding: EdgeInsets.symmetric(horizontal: 12),
    ),
    checkboxTheme: CheckboxThemeData(
      side: const BorderSide(color: AppColors.borderStrong),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.mint
            : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(Color(0xFF04221C)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.mint,
      inactiveTrackColor: AppColors.border,
      thumbColor: AppColors.mint,
      overlayColor: AppColors.mint.withValues(alpha: 0.12),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.mint,
      linearTrackColor: AppColors.border,
      circularTrackColor: AppColors.border,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.panelAlt,
      contentTextStyle: const TextStyle(color: AppColors.text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.large),
        side: const BorderSide(color: AppColors.border),
      ),
      titleTextStyle: textTheme.titleLarge,
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgSoft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.panelAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      textStyle: const TextStyle(color: AppColors.text, fontSize: 12),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(
        AppColors.borderStrong.withValues(alpha: 0.8),
      ),
      radius: const Radius.circular(8),
      thickness: const WidgetStatePropertyAll(6),
    ),
  );
}
