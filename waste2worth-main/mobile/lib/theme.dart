import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens – colors from design/stitch/verdant_harvest/DESIGN.md, plus a matching night palette.
/// Every screen reads colors from here (never hard-coded), so light and dark mode always match.
class W2W {
  /// Set by the app when the light/dark theme is applied.
  static bool dark = false;

  static Color _c(int light, int night) => Color(dark ? night : light);

  static Color get primary => _c(0xFF156A5C, 0xFF3FB39C);
  static Color get primaryContainer => _c(0xFF8CD8C6, 0xFF2E6B5F);
  static Color get secondaryContainer => _c(0xFFA3EFD8, 0xFF1F4E44);
  static Color get tertiary => _c(0xFF8E4E18, 0xFFF0B07A);
  static Color get tertiaryContainer => _c(0xFFFFBB8C, 0xFF5A3A1E);
  static Color get surface => _c(0xFFF4FFF9, 0xFF0E1513);
  static Color get surfaceLow => _c(0xFFD1FEE9, 0xFF1A2B26);
  static Color get card => _c(0xFFFFFFFF, 0xFF16201D);
  static Color get cardMuted => _c(0xFFF7FBF9, 0xFF121A18);
  static Color get line => _c(0xFFDCEFE7, 0xFF26352F);
  static Color get onSurface => _c(0xFF002116, 0xFFE2ECE8);
  static Color get onSurfaceVariant => _c(0xFF3F4946, 0xFFAAB9B4);
  static Color get outline => _c(0xFFBEC9C5, 0xFF485652);
  static Color get error => _c(0xFFBA1A1A, 0xFFFF8A80);
  static Color get errorContainer => _c(0xFFFFDAD6, 0xFF4A1F1C);
  static Color get warning => _c(0xFFF9A825, 0xFFFFC857);
  /// Text/icons placed on a primary (green) background.
  static Color get onPrimary => _c(0xFFFFFFFF, 0xFF00201A);
  /// Gradient used by headers (brand band).
  static List<Color> get brandGradient => dark ? const [Color(0xFF0F4D43), Color(0xFF17695B)] : const [Color(0xFF156A5C), Color(0xFF1F8A76)];

  // spacing & shape scale used across the app
  static const double radius = 16;
  static const double radiusSmall = 12;
  static const double gap = 12;
  static const double page = 16;
}

ThemeData buildTheme({bool arabic = false, bool dark = false}) {
  W2W.dark = dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: W2W.primary,
    brightness: dark ? Brightness.dark : Brightness.light,
    onPrimary: W2W.onPrimary,
    onSurface: W2W.onSurface,
    surfaceContainerHighest: W2W.surfaceLow,
    outline: W2W.outline,
    primary: W2W.primary,
    secondary: W2W.primary,
    tertiary: W2W.tertiary,
    error: W2W.error,
    surface: W2W.surface,
  );
  final base = (dark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(bodyColor: W2W.onSurface, displayColor: W2W.onSurface);
  final body = arabic ? GoogleFonts.cairoTextTheme(base) : GoogleFonts.plusJakartaSansTextTheme(base);
  TextStyle head({double? fontSize, FontWeight? fontWeight, Color? color}) => arabic
      ? GoogleFonts.cairo(fontSize: fontSize, fontWeight: FontWeight.w700, color: color)
      : GoogleFonts.epilogue(fontSize: fontSize, fontWeight: fontWeight, color: color);
  final text = body.copyWith(
    headlineLarge: head(fontSize: 28, fontWeight: FontWeight.w700, color: W2W.onSurface),
    headlineMedium: head(fontSize: 24, fontWeight: FontWeight.w600, color: W2W.onSurface),
    headlineSmall: head(fontSize: 20, fontWeight: FontWeight.w600, color: W2W.onSurface),
    titleLarge: head(fontSize: 18, fontWeight: FontWeight.w600, color: W2W.onSurface),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    // 48 dp touch targets everywhere (accessibility)
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    colorScheme: scheme,
    scaffoldBackgroundColor: W2W.surface,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: W2W.surface,
      foregroundColor: W2W.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: head(fontSize: 20, fontWeight: FontWeight.w600, color: W2W.onSurface),
    ),
    cardTheme: CardThemeData(
      color: W2W.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(W2W.radius),
        side: BorderSide(color: W2W.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: W2W.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(W2W.radiusSmall), borderSide: BorderSide(color: W2W.outline)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(W2W.radiusSmall), borderSide: BorderSide(color: W2W.outline)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(W2W.radiusSmall), borderSide: BorderSide(color: W2W.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(W2W.radiusSmall), borderSide: BorderSide(color: W2W.error)),
      labelStyle: TextStyle(color: W2W.onSurfaceVariant),
      hintStyle: TextStyle(color: W2W.onSurfaceVariant.withValues(alpha: .7)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: (arabic ? GoogleFonts.cairo : GoogleFonts.plusJakartaSans)(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: W2W.card,
      indicatorColor: W2W.secondaryContainer,
      labelTextStyle: WidgetStatePropertyAll((arabic ? GoogleFonts.cairo : GoogleFonts.plusJakartaSans)(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    // One button family: dark green = the main decision, light green = secondary, outline = optional.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: W2W.primary,
        side: BorderSide(color: W2W.primary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: (arabic ? GoogleFonts.cairo : GoogleFonts.plusJakartaSans)(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: W2W.primary, textStyle: (arabic ? GoogleFonts.cairo : GoogleFonts.plusJakartaSans)(fontWeight: FontWeight.w600)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: W2W.primary,
      foregroundColor: W2W.onPrimary,
      shape: const StadiumBorder(),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: (arabic ? GoogleFonts.cairo : GoogleFonts.plusJakartaSans)(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide.none,
      backgroundColor: W2W.surfaceLow,
      selectedColor: W2W.secondaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerTheme: DividerThemeData(color: W2W.line, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: W2W.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: W2W.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    popupMenuTheme: PopupMenuThemeData(color: W2W.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    listTileTheme: ListTileThemeData(iconColor: W2W.primary, textColor: W2W.onSurface, minVerticalPadding: 10),
    iconTheme: IconThemeData(color: W2W.onSurface),
    expansionTileTheme: const ExpansionTileThemeData(shape: Border(), collapsedShape: Border()),
    // Light, quick transitions between screens on every platform (web included).
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
