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

enum AppPaperTheme { washi, kinari, asagi }

extension AppPaperThemeX on AppPaperTheme {
  String get label => switch (this) {
    AppPaperTheme.washi => '和紙（標準）',
    AppPaperTheme.kinari => '生成り文庫',
    AppPaperTheme.asagi => '薄藍和紙',
  };

  String get description => switch (this) {
    AppPaperTheme.washi => '温かみのある標準の和紙色',
    AppPaperTheme.kinari => '文庫本のような落ち着いた生成り紙',
    AppPaperTheme.asagi => '涼やかで静謐な薄藍色の和紙',
  };

  bool get isPlusOnly => this != AppPaperTheme.washi;
}

class HongoyomiPaperColors extends ThemeExtension<HongoyomiPaperColors> {
  const HongoyomiPaperColors({
    required this.paper,
    required this.surface,
    required this.line,
    required this.forestSoft,
  });

  final Color paper;
  final Color surface;
  final Color line;
  final Color forestSoft;

  static const washi = HongoyomiPaperColors(
    paper: C.paper,
    surface: C.surface,
    line: C.line,
    forestSoft: C.forestSoft,
  );

  static const kinari = HongoyomiPaperColors(
    paper: Color(0xFFEDE4D3),
    surface: Color(0xFFF9F4E8),
    line: Color(0xFFD5C9B4),
    forestSoft: Color(0xFFDFDFCE),
  );

  static const asagi = HongoyomiPaperColors(
    paper: Color(0xFFEAEFF0),
    surface: Color(0xFFF7FAFA),
    line: Color(0xFFCFDADE),
    forestSoft: Color(0xFFD7E5E2),
  );

  factory HongoyomiPaperColors.fromTheme(AppPaperTheme theme) =>
      switch (theme) {
        AppPaperTheme.washi => washi,
        AppPaperTheme.kinari => kinari,
        AppPaperTheme.asagi => asagi,
      };

  static HongoyomiPaperColors of(BuildContext context) =>
      Theme.of(context).extension<HongoyomiPaperColors>() ?? washi;

  @override
  HongoyomiPaperColors copyWith({
    Color? paper,
    Color? surface,
    Color? line,
    Color? forestSoft,
  }) => HongoyomiPaperColors(
    paper: paper ?? this.paper,
    surface: surface ?? this.surface,
    line: line ?? this.line,
    forestSoft: forestSoft ?? this.forestSoft,
  );

  @override
  HongoyomiPaperColors lerp(
    covariant ThemeExtension<HongoyomiPaperColors>? other,
    double t,
  ) {
    if (other is! HongoyomiPaperColors) return this;
    return HongoyomiPaperColors(
      paper: Color.lerp(paper, other.paper, t) ?? paper,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      line: Color.lerp(line, other.line, t) ?? line,
      forestSoft: Color.lerp(forestSoft, other.forestSoft, t) ?? forestSoft,
    );
  }
}

ThemeData buildHongoyomiTheme({
  AppPaperTheme paperTheme = AppPaperTheme.washi,
}) {
  final palette = HongoyomiPaperColors.fromTheme(paperTheme);
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: palette.paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.forest,
      surface: palette.surface,
    ).copyWith(primary: C.forest, secondary: C.clay, outline: palette.line),
    extensions: [palette],
    fontFamily: 'Noto Sans JP',
    fontFamilyFallback: const ['Hiragino Sans', 'Yu Gothic', 'Meiryo'],
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 16, height: 1.65, color: C.ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.6, color: C.ink),
      bodySmall: TextStyle(fontSize: 12, height: 1.5, color: C.muted),
    ),
    dividerTheme: DividerThemeData(
      color: palette.line,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      hintStyle: const TextStyle(color: C.muted),
      prefixIconColor: C.muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: palette.line),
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
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      modalBackgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
  );
}

String fullDate(DateTime d) => '${d.year}年${d.month}月${d.day}日';
