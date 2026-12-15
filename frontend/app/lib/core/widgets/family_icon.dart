import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

class FamilyIconOption {
  const FamilyIconOption(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;
}

const familyIconOptions = <FamilyIconOption>[
  FamilyIconOption('heart', 'Coração', FamilyIcons.favorite),
  FamilyIconOption('home', 'Lar', FamilyIcons.homeOutlined),
  FamilyIconOption('people', 'Família', FamilyIcons.peopleOutline),
  FamilyIconOption('star', 'Estrela', FamilyIcons.starRounded),
  FamilyIconOption('flower', 'Flor', FamilyIcons.localFloristOutlined),
  FamilyIconOption('book', 'História', FamilyIcons.menuBookOutlined),
  FamilyIconOption('music', 'Música', FamilyIcons.musicNoteOutlined),
  FamilyIconOption('camera', 'Memórias', FamilyIcons.photoCameraOutlined),
];

FamilyIconOption? familyIconOption(String? key) {
  if (key == null || key.isEmpty) return null;
  for (final option in familyIconOptions) {
    if (option.key == key) return option;
  }
  return null;
}
