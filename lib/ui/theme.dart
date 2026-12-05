import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

/// Design tokens, copied from the original web UI (style.css).
class AppColors {
  static const bg = Color(0xFFECECED);
  static const card = Colors.white;
  static const ink = Color(0xFF0E0E10);
  static const mute = Color(0xFF85858C);
  static const dim = Color(0xFFB3B3B9);
  static const line = Color(0xFFEFEFF1);
  static const soft = Color(0xFFF4F4F5);
  /// unfilled part of progress bars
  static const track = Color(0xFFE6E6EA);
  static const green = Color(0xFF16A34A);
  static const green2 = Color(0xFF4ADE80);
  static const orange = Color(0xFFF59E0B);
  static const red = Color(0xFFE5484D);
}

const String kSerif = 'InstrumentSerif';

/// Apple devices use the system font (San Francisco, which can't be bundled in an Android app);
/// everything else uses the bundled Inter.
String? get kSansFamily => defaultTargetPlatform == TargetPlatform.iOS ? null : 'Inter';

TextStyle serif(
  double size, {
  Color? color = AppColors.ink,
  double letterSpacing = 0,
  FontStyle style = FontStyle.normal,
  double height = 1.0,
}) =>
    TextStyle(
      fontFamily: kSerif,
      fontSize: size,
      color: color,
      letterSpacing: letterSpacing,
      fontStyle: style,
      height: height,
      fontWeight: FontWeight.w400,
    );

TextStyle sans(
  double size, {
  Color? color = AppColors.ink,
  FontWeight weight = FontWeight.w400,
  double height = 1.35,
  double letterSpacing = -0.1,
}) =>
    TextStyle(
      fontFamily: kSansFamily,
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
    );

const Map<String, Color> kCatColor = {
  'Quick Commerce': Color(0xFF16A34A),
  'Food Delivery': Color(0xFFF59E0B),
  'Eating Out': Color(0xFF0EA5E9),
  'Shopping': Color(0xFF6366F1),
  'Transport': Color(0xFF14B8A6),
  'Entertainment': Color(0xFFEC4899),
  'Groceries': Color(0xFF84CC16),
  'Tea & Snacks': Color(0xFFA16207),
  'Nightlife': Color(0xFF8B5CF6),
  'Subscriptions': Color(0xFF06B6D4),
  'Personal Care': Color(0xFFF43F5E),
  'Health': Color(0xFFEF4444),
  'Bills & Utilities': Color(0xFF64748B),
  'Travel': Color(0xFF3B82F6),
  'Rent': Color(0xFF0E0E10),
  'Other': Color(0xFFA1A1AA),
};

const Map<String, IconData> kCatIcon = {
  'Quick Commerce': Icons.bolt_rounded,
  'Food Delivery': Icons.inventory_2_outlined,
  'Eating Out': Icons.restaurant_rounded,
  'Shopping': Icons.shopping_bag_outlined,
  'Transport': Icons.directions_bus_outlined,
  'Entertainment': Icons.movie_outlined,
  'Groceries': Icons.shopping_basket_outlined,
  'Tea & Snacks': Icons.local_cafe_outlined,
  'Nightlife': Icons.nightlight_outlined,
  'Subscriptions': Icons.play_arrow_rounded,
  'Personal Care': Icons.content_cut_rounded,
  'Health': Icons.favorite_border_rounded,
  'Bills & Utilities': Icons.lightbulb_outline_rounded,
  'Travel': Icons.send_outlined,
  'Rent': Icons.home_outlined,
  'Other': Icons.more_horiz_rounded,
};

Color colorOf(String category) => kCatColor[category] ?? kCatColor['Other']!;
IconData iconOf(String category) => kCatIcon[category] ?? kCatIcon['Other']!;

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: kSansFamily,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.ink, brightness: Brightness.light).copyWith(
      primary: AppColors.ink,
      surface: AppColors.bg,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.ink),
  );
}
