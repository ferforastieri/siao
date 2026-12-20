library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'src/family_fields.dart';

export 'src/family_button.dart';
export 'src/family_buttons.dart';
export 'src/family_checkbox.dart';
export 'src/family_fields.dart';
export 'src/family_icons.dart';
export 'src/family_skeleton.dart';
export 'src/family_surfaces.dart';

const defaultPrimary = Color(0xff9f4d4d);
const paper = Color(0xfffefbf3);
const paperDeep = Color(0xfffbebdc);
const ink = Color(0xff542a30);

enum FamilyFont { nunitoSans, cormorantGaramond }

FamilyFont familyFontFromApi(String? value) => switch (value) {
  'cormorantGaramond' => FamilyFont.cormorantGaramond,
  _ => FamilyFont.nunitoSans,
};

ThemeData familyTheme({
  Color primary = defaultPrimary,
  FamilyFont font = FamilyFont.nunitoSans,
  Brightness brightness = Brightness.light,
}) {
  final dark = brightness == Brightness.dark;
  final base = ThemeData(brightness: brightness, useMaterial3: true);
  final textTheme = font == FamilyFont.cormorantGaramond
      ? GoogleFonts.cormorantGaramondTextTheme(base.textTheme)
      : GoogleFonts.nunitoSansTextTheme(base.textTheme);
  final effectivePrimary =
      dark ? Color.lerp(primary, paper, .36)! : primary;
  final onPrimary = dark ? const Color(0xff231114) : Colors.white;
  final surface = dark ? const Color(0xff352023) : paper;
  final foreground = dark ? paper : ink;
  return base.copyWith(
    colorScheme: ColorScheme.fromSeed(
      seedColor: effectivePrimary,
      primary: effectivePrimary,
      onPrimary: onPrimary,
      onSecondary: onPrimary,
      surface: surface,
      onSurface: foreground,
      onSurfaceVariant: dark ? Color.lerp(primary, paper, .68) : ink,
      brightness: brightness,
    ),
    scaffoldBackgroundColor: surface,
    visualDensity: VisualDensity.standard,
    textTheme: textTheme.apply(bodyColor: foreground, displayColor: foreground),
    cardTheme: CardThemeData(
      color: dark ? const Color(0xff3a2023) : const Color(0xfffffdf8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: effectivePrimary.withValues(alpha: .22)),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      contentPadding: familyFieldContentPadding,
      constraints: const BoxConstraints(minHeight: familyFieldHeight),
      prefixIconConstraints: BoxConstraints.tightFor(
        width: familyFieldHeight,
        height: familyFieldHeight,
      ),
      suffixIconConstraints: BoxConstraints.tightFor(
        width: familyFieldHeight,
        height: familyFieldHeight,
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: effectivePrimary,
        foregroundColor: onPrimary,
        minimumSize: const Size(0, familyFieldHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: effectivePrimary,
        minimumSize: const Size(0, familyFieldHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: effectivePrimary,
        side: BorderSide(color: effectivePrimary.withValues(alpha: .55)),
        minimumSize: const Size(0, familyFieldHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, familyFieldHeight)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        fixedSize: const Size.square(familyFieldHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(surface),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
      headerBackgroundColor: effectivePrimary,
      headerForegroundColor: onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: effectivePrimary.withValues(alpha: .14),
      side: BorderSide(color: effectivePrimary.withValues(alpha: .22)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
  );
}

Color? parseFamilyColor(String? value) {
  if (value == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
    return null;
  }
  return Color(int.parse('ff${value.substring(1)}', radix: 16));
}
