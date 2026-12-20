import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';

class ChatFloatingButton extends StatelessWidget {
  const ChatFloatingButton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Positioned(
      left: 18,
      bottom: 18,
      child: FloatingActionButton.extended(
        heroTag: 'global-chat',
        onPressed: () => context.openAppRoute('/chat'),
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
        icon: const Icon(FamilyIcons.chatBubbleOutline),
        label: const Text('Chat'),
      ),
    );
  }
}
