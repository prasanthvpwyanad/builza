import 'package:flutter/material.dart';

class AppColors {
  static const navy = Color(0xFF102D50);
  static const blue = Color(0xFF1677D2);
  static const sky = Color(0xFF27A8F2);
  static const background = Color(0xFFF5F8FC);
  static const ink = Color(0xFF172B43);
  static const muted = Color(0xFF718096);
  static const placeholder = Color(0xFFB7C0CC);
  static const green = Color(0xFF159B72);
  static const red = Color(0xFFD94B55);
  static const line = Color(0xFFC5CED8);
  static const lineTrack = Color(0xFFE7EDF3);
}

class AppType {
  static const family = 'Inter';

  static const projectTitle = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.15,
    height: 1.25,
    color: AppColors.ink,
  );

  static const page = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.15,
    height: 1.2,
    color: AppColors.ink,
    fontSize: 24,
  );

  static const section = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.15,
    height: 1.25,
    color: AppColors.ink,
    fontSize: 18,
  );

  static const sectionEmphasis = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.15,
    height: 1.25,
    color: AppColors.ink,
    fontSize: 18,
  );

  static const card = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.15,
    height: 1.25,
    color: AppColors.ink,
    fontSize: 16,
  );

  static const list = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.1,
    height: 1.25,
    color: AppColors.ink,
    fontSize: 16,
  );

  static const sheet = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.15,
    height: 1.2,
    color: AppColors.ink,
    fontSize: 21,
  );
}

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      primary: AppColors.blue,
      secondary: AppColors.sky,
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: AppType.family,
      textTheme: const TextTheme(
        headlineLarge: AppType.page,
        headlineMedium: AppType.page,
        headlineSmall: AppType.section,
        titleLarge: AppType.section,
        titleMedium: AppType.card,
        titleSmall: AppType.list,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppType.section,
      ),
      listTileTheme: const ListTileThemeData(
        titleTextStyle: AppType.list,
      ),
      dialogTheme: const DialogThemeData(
        titleTextStyle: AppType.section,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: AppType.family, fontSize: 12, fontWeight: FontWeight.w400, letterSpacing: 0.1),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE8EEF5)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE5EF)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE5EF)),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.red, width: 1.4),
        ),
        errorStyle: const TextStyle(fontFamily: AppType.family, color: AppColors.red),
        hintStyle: const TextStyle(fontFamily: AppType.family, color: AppColors.placeholder),
        labelStyle: const TextStyle(fontFamily: AppType.family, color: AppColors.placeholder),
        floatingLabelStyle: const TextStyle(fontFamily: AppType.family, color: AppColors.muted),
      ),
    );
  }
}
