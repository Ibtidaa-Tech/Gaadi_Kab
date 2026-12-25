// Ibtidaa Tech design kit: colours, type and theme shared by every app.
import 'package:flutter/material.dart';

const Color kNavy = Color(0xFF0E4783); // exact blue of the Ibtidaa Tech logo
const Color kNavyDeep = Color(0xFF0A3462);
const Color kInk = Color(0xFF0B1B30);

/// Everything that differs between the apps.
class AppInfo {
  final String name, slug;
  final String Function() taglineOf, shareLineOf;
  final Color accent; // bright: used for nodes, fills and on navy
  final Color accentInk; // darker: readable as text on white
  const AppInfo({
    required this.name,
    required this.taglineOf,
    required this.slug,
    required this.shareLineOf,
    required this.accent,
    required this.accentInk,
  });
  static const String version = '1.0.0';
  String get tagline => taglineOf();
  String get shareLine => shareLineOf();
  String get packageId => 'com.ibtidaatech.$slug';
  String get playUrl =>
      'https://play.google.com/store/apps/details?id=$packageId';
  String get privacyUrl => 'https://ibtidaatech.com/apps/$slug/privacy';
}

/// Set once in main() before runApp.
late AppInfo appInfo;

@immutable
class Brand extends ThemeExtension<Brand> {
  final Color accent, accentText, card, line, muted, soft, header;
  const Brand({
    required this.accent,
    required this.accentText,
    required this.card,
    required this.line,
    required this.muted,
    required this.soft,
    required this.header,
  });
  static Brand of(BuildContext c) => Theme.of(c).extension<Brand>()!;
  @override
  Brand copyWith() => this;
  @override
  Brand lerp(Brand? o, double t) => t < 0.5 || o == null ? this : o;
}

ThemeData buildTheme(AppInfo app, Brightness b) {
  final bool dark = b == Brightness.dark;
  final Color bg = dark ? const Color(0xFF08131F) : const Color(0xFFF5F8FC);
  final Color card = dark ? const Color(0xFF102236) : Colors.white;
  final Color ink = dark ? const Color(0xFFE8F0FA) : kInk;
  final Color muted = dark ? const Color(0xFF9BB0C9) : const Color(0xFF52647A);
  final Color line = dark ? const Color(0xFF22394F) : const Color(0xFFDAE3EE);
  final Color primary = dark ? const Color(0xFF8DBBF2) : kNavy;
  final Color soft = dark ? const Color(0xFF17304A) : const Color(0xFFE8F0F9);
  final ColorScheme cs = ColorScheme.fromSeed(seedColor: kNavy, brightness: b)
      .copyWith(
        primary: primary,
        onPrimary: dark ? kInk : Colors.white,
        surface: card,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: line,
        outlineVariant: line,
        secondaryContainer: soft,
        onSecondaryContainer: ink,
        primaryContainer: soft,
        onPrimaryContainer: ink,
        surfaceTint: Colors.transparent,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: soft,
        tertiaryContainer: soft,
        onTertiaryContainer: ink,
      );
  final RoundedRectangleBorder shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
  );
  final ThemeData base = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: bg,
  );
  return base.copyWith(
    extensions: <ThemeExtension<dynamic>>[
      Brand(
        accent: app.accent,
        accentText: dark ? app.accent : app.accentInk,
        card: card,
        line: line,
        muted: muted,
        soft: soft,
        header: dark ? const Color(0xFF0B1D30) : kNavy,
      ),
    ],
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF0B1D30) : kNavy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 0,
      titleTextStyle: const TextStyle(
        fontFamily: 'Figtree',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: line),
      ),
    ),
    dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
    popupMenuTheme: PopupMenuThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
      shape: shape.copyWith(side: BorderSide(color: line)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      titleTextStyle: TextStyle(
        fontFamily: 'Figtree',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: card,
      shape: const RoundedRectangleBorder(),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 46),
        side: BorderSide(color: line, width: 1.4),
        foregroundColor: primary,
        textStyle: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: shape,
      side: BorderSide(color: line),
      backgroundColor: card,
      selectedColor: soft,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontFamily: 'Figtree',
        fontWeight: FontWeight.w600,
        fontSize: 14,
        color: ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      labelStyle: TextStyle(color: muted),
      hintStyle: TextStyle(color: muted.withValues(alpha: .75)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: line, width: 1.4),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: line, width: 1.4),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: primary, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: soft,
      indicatorShape: shape,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) => TextStyle(
          fontFamily: 'Figtree',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? primary : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? primary : muted,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.selected) ? primary : soft,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.selected) ? cs.onPrimary : muted,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.selected) ? primary : muted,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      actionTextColor: dark ? kNavy : app.accent,
      behavior: SnackBarBehavior.floating,
      shape: shape,
      backgroundColor: dark ? const Color(0xFFE8F0FA) : kInk,
      contentTextStyle: TextStyle(
        fontFamily: 'Figtree',
        color: dark ? kInk : Colors.white,
      ),
    ),
    listTileTheme: ListTileThemeData(iconColor: primary),
  );
}

/// Digits that do not jump when they change.
const List<FontFeature> kTabular = <FontFeature>[FontFeature.tabularFigures()];
