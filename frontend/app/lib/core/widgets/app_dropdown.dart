import 'package:family_ui/family_ui.dart' show familyFieldHeight;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppDropdownAction<T> {
  const AppDropdownAction({
    required this.value,
    required this.label,
    required this.icon,
    this.destructive = false,
  });

  final T value;
  final String label;
  final IconData icon;
  final bool destructive;
}

class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.actions,
    required this.onSelected,
    required this.child,
    this.tooltip,
  });

  final List<AppDropdownAction<T>> actions;
  final ValueChanged<T> onSelected;
  final Widget child;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return PopupMenuButton<T>(
      tooltip: tooltip,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: palette.card,
      elevation: 14,
      shadowColor: palette.primary.withValues(alpha: .20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.border),
      ),
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final action in actions)
          PopupMenuItem<T>(
            value: action.value,
            height: familyFieldHeight,
            padding: EdgeInsets.zero,
            child: SizedBox(
              height: familyFieldHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(
                      action.icon,
                      size: 20,
                      color: action.destructive
                          ? Colors.redAccent
                          : palette.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        action.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: action.destructive
                              ? Colors.redAccent
                              : palette.foreground,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
      child: child,
    );
  }
}
