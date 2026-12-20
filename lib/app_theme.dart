import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

const floraPlum = Color(0xFF21161D);
const floraPlumLight = Color(0xFF302129);
const floraRose = Color(0xFFFFA5BD);
const floraRosePale = Color(0xFF50313F);
const floraCream = floraPlum;
const floraInk = Color(0xFFFFF7F1);
const floraMuted = Color(0xFFCBB5BF);
const floraBorder = Color(0xFF543D49);
const floraSage = Color(0xFFA5DFC0);
const displayStyle = TextStyle(
  fontFamily: 'DMSerif',
  color: floraInk,
  fontWeight: FontWeight.w400,
  height: 1.15,
);

ThemeData floraTheme() {
  final colors = ColorScheme.fromSeed(
    brightness: Brightness.dark,
    seedColor: floraRose,
    primary: floraRose,
    onPrimary: floraPlum,
    secondary: floraRose,
    surface: floraPlumLight,
    onSurface: floraInk,
    onSurfaceVariant: floraMuted,
    outline: floraBorder,
    surfaceContainerHigh: floraPlumLight,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: floraBorder),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        TargetPlatform.fuchsia: ZoomPageTransitionsBuilder(),
      },
    ),
    scaffoldBackgroundColor: floraPlum,
    dividerColor: floraBorder,
    textTheme: const TextTheme(
      displayLarge: TextStyle(color: floraInk),
      displayMedium: TextStyle(color: floraInk),
      displaySmall: TextStyle(color: floraInk),
      headlineLarge: TextStyle(color: floraInk),
      headlineMedium: TextStyle(color: floraInk),
      headlineSmall: TextStyle(
        color: floraInk,
        fontFamily: 'DMSerif',
        fontWeight: FontWeight.w400,
      ),
      titleLarge: TextStyle(
        color: floraInk,
        fontFamily: 'DMSerif',
        fontWeight: FontWeight.w400,
      ),
      titleMedium: TextStyle(color: floraInk),
      titleSmall: TextStyle(color: floraInk),
      bodyLarge: TextStyle(color: floraInk),
      bodyMedium: TextStyle(color: floraInk),
      bodySmall: TextStyle(color: floraMuted),
      labelLarge: TextStyle(color: floraInk),
      labelMedium: TextStyle(color: floraInk),
      labelSmall: TextStyle(color: floraMuted),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: floraPlum,
      foregroundColor: floraInk,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: displayStyle.copyWith(fontSize: 26),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: floraPlumLight,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          fontSize: 12,
          color: states.contains(WidgetState.selected) ? floraRose : floraMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? floraRose : floraMuted,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: floraPlumLight,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: floraBorder),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: floraInk,
      contentTextStyle: TextStyle(color: floraPlum),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: floraPlumLight,
      labelStyle: const TextStyle(color: floraMuted),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: floraRose, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: floraRose,
        foregroundColor: floraPlum,
        minimumSize: const Size(48, 46),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
