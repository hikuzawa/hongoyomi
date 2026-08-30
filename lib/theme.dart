import 'package:flutter/material.dart';

/// 本ごよみの色。紙と栞を思わせる暖色を保ちながら、彩度と明度の差を
/// ゆるめて、輪郭よりも面と余白で情報を分けるようにしている。
abstract final class C {
  /// 背景の生成り。
  static const paper = Color(0xFFFAF6F0);

  /// 面を一段沈ませたいときの、やわらかい下地。
  static const paperDeep = Color(0xFFF3ECE3);

  /// カードやシートの地。
  static const surface = Color(0xFFFFFDFA);

  /// 本文。真っ黒を避けた暖かい墨色。
  static const ink = Color(0xFF3E3A34);

  /// 補助テキスト。背景に対して4.5:1を確保している。
  static const muted = Color(0xFF756D63);

  /// ごく淡い区切り線。影と併用し、単独では主張させない。
  static const line = Color(0xFFEDE3D6);

  /// 主要操作と読了。
  static const sage = Color(0xFF46785E);
  static const sageSoft = Color(0xFFE7F1EB);

  /// 強調と読書中。
  static const apricot = Color(0xFFA85735);
  static const apricotSoft = Color(0xFFFBEDE4);

  /// 積読。
  static const moss = Color(0xFF61734E);
  static const mossSoft = Color(0xFFEDF1E7);

  /// 読みたい。
  static const sky = Color(0xFF4F7189);
  static const skySoft = Color(0xFFE9F0F5);
}

/// 角丸。要素の大きさに合わせて丸みも大きくし、画面全体の輪郭をゆるめる。
abstract final class R {
  static const sheet = 34.0;
  static const panel = 28.0;
  static const card = 22.0;
  static const field = 20.0;
  static const cover = 12.0;
  static const small = 14.0;

  static BorderRadius get panelRadius => BorderRadius.circular(panel);
  static BorderRadius get cardRadius => BorderRadius.circular(card);
  static BorderRadius get fieldRadius => BorderRadius.circular(field);
}

/// 面を浮かせるための影。輪郭線の代わりに使うので、広く薄くぼかす。
List<BoxShadow> softShadow({
  double blur = 26,
  double y = 10,
  double opacity = .05,
}) => [
  BoxShadow(
    color: const Color(0xFF6B5B45).withValues(alpha: opacity),
    blurRadius: blur,
    offset: Offset(0, y),
  ),
];

const _sansFamily = 'Noto Sans JP';
const _sansFallback = ['Hiragino Sans', 'Yu Gothic', 'Meiryo'];

/// 本文と操作ラベルのゴシック体。
///
/// テーマの`fontFamily`は`TextTheme`にしか届かず、`ButtonStyle.textStyle`や
/// `SnackBarThemeData.contentTextStyle`のように丸ごと差し替わる場所には
/// 効かない。そうした場所ではこれを使い、日本語が欠けないようにする。
TextStyle sans({
  double? size,
  Color? color,
  FontWeight? weight,
  double? height,
}) => TextStyle(
  fontFamily: _sansFamily,
  fontFamilyFallback: _sansFallback,
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
);

/// 見出しと書名に使う明朝体。
TextStyle serif(
  double size, {
  Color color = C.ink,
  FontWeight weight = FontWeight.w600,
  double height = 1.45,
}) => TextStyle(
  fontFamily: 'Noto Serif JP',
  fontFamilyFallback: const ['Hiragino Mincho ProN', 'Yu Mincho', 'serif'],
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
);

/// 小見出しに添える短い説明文。大文字の柱見出しの代わりに使う。
TextStyle get noteStyle =>
    const TextStyle(color: C.muted, fontSize: 12, height: 1.6);

ThemeData hongoyomiTheme() {
  final radius = RoundedRectangleBorder(borderRadius: R.cardRadius);
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: C.paper,
    colorScheme: ColorScheme.fromSeed(seedColor: C.sage, surface: C.surface)
        .copyWith(
          primary: C.sage,
          secondary: C.apricot,
          outline: C.line,
          surfaceTint: Colors.transparent,
        ),
    fontFamily: _sansFamily,
    fontFamilyFallback: _sansFallback,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 16, height: 1.75, color: C.ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.7, color: C.ink),
      bodySmall: TextStyle(fontSize: 12, height: 1.6, color: C.muted),
    ),
    dividerTheme: const DividerThemeData(color: C.line, thickness: 1, space: 1),
    iconTheme: const IconThemeData(color: C.muted),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.paperDeep,
      hintStyle: sans(color: C.muted),
      labelStyle: sans(color: C.muted),
      floatingLabelStyle: sans(color: C.sage),
      prefixIconColor: C.muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: R.fieldRadius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: R.fieldRadius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: R.fieldRadius,
        borderSide: const BorderSide(color: C.sage, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: sans(weight: FontWeight.w700, size: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.ink,
        shape: const StadiumBorder(),
        side: const BorderSide(color: C.line, width: 1.4),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: C.sage,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: C.muted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: C.paperDeep,
      selectedColor: C.sageSoft,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: sans(color: C.ink, size: 13, weight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    listTileTheme: ListTileThemeData(shape: radius, iconColor: C.muted),
    dialogTheme: DialogThemeData(
      backgroundColor: C.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: R.panelRadius),
      titleTextStyle: serif(21),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF4B443C),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentTextStyle: sans(color: const Color(0xFFFAF6F0), height: 1.6),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.surface,
      modalBackgroundColor: C.surface,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.surface,
      indicatorColor: C.sageSoft,
      indicatorShape: const StadiumBorder(),
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => sans(
          size: 11,
          height: 1.4,
          weight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? C.sage : C.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 23,
          color: states.contains(WidgetState.selected) ? C.sage : C.muted,
        ),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: C.sage,
      linearTrackColor: C.paperDeep,
      circularTrackColor: C.paperDeep,
    ),
  );
}
