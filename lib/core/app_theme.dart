import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  AppColors._();

  static const Color black = Color(0xFF000000);
  static const Color background = Color(0xFF050505);
  static const Color sheet = Color(0xFF161616);
  static const Color surface = Color(0xFF1C1C1C);
  static const Color surfaceHigh = Color(0xFF242424);
  static const Color card = Color(0xFF262626);
  static const Color border = Color(0xFF2D2D2D);
  static const Color text = Color(0xFFEEEEEE);
  static const Color muted = Color(0xFF999999);
  static const Color dim = Color(0xFF777777);
  static const Color faint = Color(0xFF444444);
  static const Color danger = Color(0xFFE5484D);
  static const Color dangerText = Color(0xFFFF7075);
  static const Color favorite = Color(0xFFFF5C7A);
  static const Color success = Color(0xFF7BE495);
  static const Color premium = Color(0xFFF2C94C);
}

class AppText {
  AppText._();

  static const TextStyle display = TextStyle(
    fontSize: 30,
    height: 1.08,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    color: AppColors.text,
  );

  static const TextStyle pageTitle = TextStyle(
    fontSize: 26,
    height: 1.1,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    color: AppColors.text,
  );

  static const TextStyle headerSmall = TextStyle(
    fontSize: 18,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: 2.2,
    color: AppColors.text,
  );

  static const TextStyle sectionLabel = TextStyle(
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.8,
    color: AppColors.muted,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.text,
  );

  static const TextStyle bodyMuted = TextStyle(
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: AppColors.muted,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    height: 1.25,
    fontWeight: FontWeight.w500,
    color: AppColors.dim,
  );

  static const TextStyle captionStrong = TextStyle(
    fontSize: 12,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    color: AppColors.text,
  );

  static const TextStyle button = TextStyle(
    fontSize: 15,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
  );
}

class AppTheme {
  AppTheme._();

  static const SystemUiOverlayStyle systemOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: AppColors.sheet,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static ThemeData get dark {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        brightness: Brightness.dark,
        primary: AppColors.text,
        onPrimary: AppColors.black,
        secondary: AppColors.text,
        onSecondary: AppColors.black,
        surface: AppColors.sheet,
        onSurface: AppColors.text,
        error: AppColors.danger,
        onError: AppColors.black,
        outline: AppColors.border,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
      iconTheme: const IconThemeData(color: AppColors.text, size: 22),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.sheet,
        modalBackgroundColor: AppColors.sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
        showDragHandle: false,
      ),
      dialogTheme: DialogTheme(
        backgroundColor: AppColors.sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: const TextStyle(
          fontSize: 21,
          height: 1.15,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
        ),
        contentTextStyle: const TextStyle(
          fontSize: 14,
          height: 1.45,
          color: AppColors.muted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        actionTextColor: AppColors.text,
        contentTextStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.text,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: const TextStyle(color: AppColors.dim),
        labelStyle: const TextStyle(color: AppColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.text),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        errorStyle: const TextStyle(color: AppColors.dangerText),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.text,
        linearTrackColor: AppColors.surfaceHigh,
        refreshBackgroundColor: AppColors.sheet,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppColors.faint),
        radius: const Radius.circular(4),
        thickness: WidgetStateProperty.all(3),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.text,
        selectionColor: Color(0x55FFFFFF),
        selectionHandleColor: AppColors.text,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.text,
          foregroundColor: AppColors.black,
          disabledBackgroundColor: AppColors.faint,
          disabledForegroundColor: AppColors.dim,
          minimumSize: const Size(64, 50),
          shape: const StadiumBorder(),
          textStyle: AppText.button,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          side: const BorderSide(color: AppColors.border),
          minimumSize: const Size(64, 50),
          shape: const StadiumBorder(),
          textStyle: AppText.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.text,
          textStyle: AppText.button,
        ),
      ),
    );
  }
}
