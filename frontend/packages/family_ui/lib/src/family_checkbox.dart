import 'package:flutter/material.dart';

/// Shared checkbox used across the app so selection controls keep the same
/// visual language, rounded shape and compact spacing everywhere.
class FamilyCheckbox extends StatelessWidget {
  const FamilyCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.activeColor,
    this.size = 22,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;
  final Color? activeColor;

  /// Outer box used to align the control with adjacent text. The checkbox
  /// glyph itself stays at Material's 18px square, centered in this area.
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final disabled = onChanged == null;
    final borderColor = disabled
        ? scheme.onSurface.withValues(alpha: .28)
        : scheme.onSurfaceVariant.withValues(alpha: .68);
    return SizedBox(
      width: size,
      height: size,
      child: Checkbox(
        value: value,
        onChanged: onChanged == null
            ? null
            : (checked) => onChanged!(checked ?? false),
        activeColor: activeColor ?? scheme.primary,
        checkColor: scheme.onPrimary,
        side: BorderSide(color: borderColor, width: 1.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(size * .28),
        ),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
