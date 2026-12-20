import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The colours used across the app.
abstract final class AppColors {
  static const navy = Color(0xFF102444);
  static const navyDark = Color(0xFF0A1930);
  static const teal = Color(0xFF26B8A5);
  static const page = Color(0xFFF3F6FB);
  static const line = Color(0xFFE6EBF2);
  static const body = Color(0xFF52657F);
  static const muted = Color(0xFF66758E);
  static const green = Color(0xFF198A72);
  static const blue = Color(0xFF4269B2);
  static const amber = Color(0xFFB36B20);
  static const red = Color(0xFFC62828);
}

final ThemeData appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    primary: AppColors.navy,
    secondary: AppColors.teal,
    error: AppColors.red,
    surface: Colors.white,
  ),
  scaffoldBackgroundColor: AppColors.page,
  appBarTheme: const AppBarTheme(
    centerTitle: false, // The same on every computer and phone.
    backgroundColor: Colors.white,
    foregroundColor: AppColors.navy,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    shape: Border(bottom: BorderSide(color: AppColors.line)),
    titleTextStyle: TextStyle(
      color: AppColors.navy,
      fontSize: 18,
      fontWeight: FontWeight.w800,
    ),
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.line),
    ),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    titleTextStyle: const TextStyle(
      color: AppColors.navy,
      fontSize: 18,
      fontWeight: FontWeight.w800,
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: _fieldBorder(const Color(0xFFCBD5E3)),
    enabledBorder: _fieldBorder(const Color(0xFFCBD5E3)),
    focusedBorder: _fieldBorder(AppColors.teal, width: 2),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 46),
      side: const BorderSide(color: Color(0xFFCBD5E3)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  ),
  listTileTheme: const ListTileThemeData(iconColor: AppColors.body),
);

OutlineInputBorder _fieldBorder(Color color, {double width = 1}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );

/// How one page replaces another: it fades in and rises a little. Short and
/// cheap to draw, so it stays smooth on slow computers too.
class PageFade extends CustomTransition {
  static const duration = Duration(milliseconds: 220);

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.015),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }
}
