import 'package:family_ui/family_ui.dart' show familyFieldHeight;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppSegmentOption<T> {
  const AppSegmentOption({
    required this.value,
    this.label = '',
    this.icon,
    this.tooltip,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? tooltip;
}

class AppSegmentedToggle<T> extends StatelessWidget {
  const AppSegmentedToggle({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<AppSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Row(
      children: [
        for (final option in options)
          Expanded(
            child: Tooltip(
              message: option.tooltip ?? option.label,
              child: InkWell(
                onTap: () => onChanged(option.value),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: familyFieldHeight,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: option.value == selected
                            ? palette.primary
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (option.icon != null)
                        Icon(
                          option.icon,
                          size: 20,
                          color: option.value == selected
                              ? palette.primary
                              : palette.muted,
                        ),
                      if (option.icon != null && option.label.isNotEmpty)
                        const SizedBox(width: 7),
                      if (option.label.isNotEmpty)
                        Flexible(
                          child: Text(
                            option.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: option.value == selected
                                  ? palette.primary
                                  : palette.muted,
                              fontSize: 13,
                              fontWeight: option.value == selected
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
