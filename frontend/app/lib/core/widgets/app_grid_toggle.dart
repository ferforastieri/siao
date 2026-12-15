import 'package:flutter/material.dart';

import 'app_segmented_toggle.dart';

class AppGridToggle extends StatelessWidget {
  const AppGridToggle({
    super.key,
    required this.twoColumns,
    required this.onChanged,
  });

  final bool twoColumns;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      child: AppSegmentedToggle<bool>(
        selected: twoColumns,
        onChanged: onChanged,
        options: const [
          AppSegmentOption(
            value: true,
            icon: Icons.grid_view_rounded,
            tooltip: 'Grade 2x2',
          ),
          AppSegmentOption(
            value: false,
            icon: Icons.view_agenda_outlined,
            tooltip: 'Grade 1x1',
          ),
        ],
      ),
    );
  }
}
