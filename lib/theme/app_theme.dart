import 'package:flutter/material.dart';

import '../models/book_record.dart';

/// Color tokens for「本ごよみ — Quiet Personal Library」.
abstract final class C {
  static const paper = Color(0xFFF3F0E8);
  static const surface = Color(0xFFFBFAF6);
  static const ink = Color(0xFF24231F);
  static const muted = Color(0xFF767168);
  static const line = Color(0xFFD9D4C8);
  static const forest = Color(0xFF294B40);
  static const forestSoft = Color(0xFFDCE4DF);
  static const clay = Color(0xFFB75B3D);
  static const moss = Color(0xFF7D896D);
  static const slate = Color(0xFF657988);

  // Sister media (HON-NO-URA) subtle accents for synergy links only.
  static const honIndigo = Color(0xFF03355B);
  static const honCinnabar = Color(0xFFA43C20);
  static const honSand = Color(0xFFF6F3EF);
}

TextStyle serif(
  double size, {
  Color color = C.ink,
  FontWeight weight = FontWeight.w600,
  double height = 1.35,
}) => TextStyle(
  fontFamily: 'Noto Serif JP',
  fontFamilyFallback: const ['Hiragino Mincho ProN', 'Yu Mincho', 'serif'],
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
);

extension ReadingStatusX on ReadingStatus {
  String get label => switch (this) {
    ReadingStatus.wantToRead => '読みたい',
    ReadingStatus.unread => '積読',
    ReadingStatus.reading => '読書中',
    ReadingStatus.completed => '読了',
  };

  Color get color => switch (this) {
    ReadingStatus.wantToRead => C.slate,
    ReadingStatus.unread => C.moss,
    ReadingStatus.reading => C.clay,
    ReadingStatus.completed => C.forest,
  };
}

ThemeData buildHongoyomiTheme() => ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: C.paper,
  colorScheme: ColorScheme.fromSeed(
    seedColor: C.forest,
    surface: C.surface,
  ).copyWith(primary: C.forest, secondary: C.clay, outline: C.line),
  fontFamily: 'Noto Sans JP',
  fontFamilyFallback: const ['Hiragino Sans', 'Yu Gothic', 'Meiryo'],
  textTheme: const TextTheme(
    bodyLarge: TextStyle(fontSize: 16, height: 1.65, color: C.ink),
    bodyMedium: TextStyle(fontSize: 14, height: 1.6, color: C.ink),
    bodySmall: TextStyle(fontSize: 12, height: 1.5, color: C.muted),
  ),
  dividerTheme: const DividerThemeData(color: C.line, thickness: 1, space: 1),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: C.surface,
    hintStyle: const TextStyle(color: C.muted),
    prefixIconColor: C.muted,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: C.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: C.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: C.forest, width: 1.5),
    ),
  ),
  snackBarTheme: SnackBarThemeData(
    backgroundColor: C.ink,
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: C.surface,
    modalBackgroundColor: C.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
  ),
);

String fullDate(DateTime d) => '${d.year}年${d.month}月${d.day}日';
