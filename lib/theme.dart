import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'moroccan.dart';

// Palette marocaine : bleu Majorelle, sable de Marrakech, safran, terre cuite et vert zellige.
const kBg = Color(0xFFF8F3E8); // fond des pages (sable de Marrakech)
const kCard = Color(0xFFFFFDF8); // cartes (crème)
const kPrimary = Color(0xFF1E3F8A); // bleu Majorelle (principal)
const kPrimaryLight = Color(0xFF2F63B8); // bleu zellige (dégradés)
const kDeep = Color(0xFF10265A); // indigo profond (fin des dégradés)
const kGold = Color(0xFFC8962E); // safran / or (accent)
const kPale = Color(0xFFE4EAF7); // bleu très pâle
const kInk = Color(0xFF1F2430); // texte
const kMuted = Color(0xFF6A6558); // texte secondaire
const kLine = Color(0xFFE6DCC6); // fines bordures (sable)
const kTerracotta = Color(0xFFB8432F); // terre cuite de Fès
const kGreen = Color(0xFF0B6B45); // vert zellige
const kGoldLight = Color(0xFFE6C77E); // or clair (texte sur fond sombre)

// Mode sombre : nuit indigo de Chefchaouen.
const kDarkBg = Color(0xFF0B1330);
const kDarkCard = Color(0xFF131D40);
const kDarkInk = Color(0xFFF1EBDD);
const kDarkMuted = Color(0xFFA9A8B8);
const kDarkLine = Color(0xFF263262);
const kDarkAccent = Color(0xFF8FB0F0);

/// Initiales d'un nom complet (ex. « Sara El Amrani » -> « SE »).
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

/// Pastille d'initiales, sobre. [key] est conservé pour compatibilité (anciens avatars).
Widget avatar(String key, String name, {double radius = 14, Color? color}) {
  const palette = [Color(0xFF1E3F8A), Color(0xFFB8432F), Color(0xFF0B6B45), Color(0xFF7A3E8E), Color(0xFFB07A1C)];
  final c = color ?? palette[name.hashCode.abs() % palette.length];
  return CircleAvatar(
    radius: radius,
    backgroundColor: c,
    child: Text(initials(name),
        style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.78)),
  );
}

/// Police des titres. Sans couleur imposée, elle prend celle du thème (clair/sombre).
TextStyle titleFont(double size, {Color? color, FontWeight w = FontWeight.w700, double? height}) =>
    GoogleFonts.amiri(fontSize: size, fontWeight: w, color: color, height: height);

ThemeData buildTheme([Brightness b = Brightness.light]) {
  final dark = b == Brightness.dark;
  final bg = dark ? kDarkBg : kBg;
  final card = dark ? kDarkCard : kCard;
  final ink = dark ? kDarkInk : kInk;
  final muted = dark ? kDarkMuted : kMuted;
  final line = dark ? kDarkLine : kLine;
  final accent = dark ? kDarkAccent : kPrimary;
  final pale = dark ? const Color(0xFF1E2C5E) : kPale;
  final cs = ColorScheme.fromSeed(seedColor: kPrimary, brightness: b).copyWith(
    primary: accent,
    onPrimary: dark ? kDarkBg : Colors.white,
    primaryContainer: pale,
    onPrimaryContainer: ink,
    secondary: kGold,
    onSecondary: Colors.white,
    secondaryContainer: dark ? const Color(0xFF2E2814) : const Color(0xFFF7EBCF),
    onSecondaryContainer: ink,
    tertiary: kPrimaryLight,
    surface: bg,
    onSurface: ink,
    surfaceContainerLow: card,
    surfaceContainer: dark ? const Color(0xFF172250) : const Color(0xFFFBF7EE),
    surfaceContainerHigh: dark ? const Color(0xFF1B2859) : const Color(0xFFFDFAF3),
    surfaceContainerHighest: dark ? const Color(0xFF243068) : const Color(0xFFEFE7D4),
    outline: muted,
    outlineVariant: line,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: b);
  final body = GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: ink, displayColor: ink);
  final text = body.copyWith(
    headlineMedium: titleFont(24, color: ink),
    titleLarge: titleFont(20, color: ink),
    titleMedium: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: ink),
  );
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: bg,
    pageTransitionsTheme: PageTransitionsTheme(builders: <TargetPlatform, PageTransitionsBuilder>{
      for (final p in TargetPlatform.values) p: const FadeUpwardsPageTransitionsBuilder(),
    }),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: line)),
    ),
    dividerTheme: DividerThemeData(color: line, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: titleFont(20, color: ink),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: pale,
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? accent : muted)),
      labelTextStyle: WidgetStatePropertyAll(GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 12, color: ink)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: card,
      indicatorColor: pale,
      selectedIconTheme: IconThemeData(color: accent),
      unselectedIconTheme: IconThemeData(color: muted),
      selectedLabelTextStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, color: accent),
      unselectedLabelTextStyle: GoogleFonts.inter(fontWeight: FontWeight.w500, color: muted),
    ),
    chipTheme: ChipThemeData(
      selectedColor: pale,
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      side: BorderSide(color: line),
      labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, color: ink, fontSize: 13),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: dark ? kDarkBg : Colors.white,
      shape: rounded,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: accent,
      linearTrackColor: pale,
      circularTrackColor: pale,
    ),
    inputDecorationTheme: InputDecorationTheme(
      focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: accent, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: dark ? kDarkBg : Colors.white,
        shape: rounded,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: rounded,
        foregroundColor: accent,
        side: BorderSide(color: line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: accent)),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? kDarkCard : kDeep,
      contentTextStyle: GoogleFonts.inter(color: Colors.white),
      shape: rounded,
    ),
  );
}

/// Champ de formulaire sobre (fond gris clair, coins arrondis).
InputDecoration fieldDeco(BuildContext context, String label, {Widget? suffix, IconData? icon, String? hint}) {
  final cs = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    suffixIcon: suffix,
    filled: true,
    fillColor: cs.surfaceContainerHighest.withOpacity(0.55),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: cs.primary, width: 1.5)),
  );
}

/// Petite pastille claire, avec icône ou widget optionnel (utilisée sur les bandeaux sombres).
Widget pill(String t, {IconData? icon, Widget? leading}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (leading != null) ...[leading, const SizedBox(width: 6)],
        if (icon != null) ...[Icon(icon, size: 16, color: kGoldLight), const SizedBox(width: 6)],
        Text(t, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13)),
      ]),
    );

/// Titre de section : petite étoile zellige dorée + libellé.
Widget sectionTitle(BuildContext context, String t, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(children: [
        const ZelligeStar(size: 18, color: kGold),
        const SizedBox(width: 10),
        Expanded(child: Text(t, style: Theme.of(context).textTheme.titleMedium)),
        if (trailing != null) trailing,
      ]),
    );
