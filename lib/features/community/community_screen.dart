import 'package:material_ui/material_ui.dart';

import '../chat/chat_screen.dart';

import 'community_legacy_screen.dart' as legacy;

export 'community_legacy_screen.dart'
    hide CommunityScreen;

// ==================================================
// MOBILEFITNESS SOCIAL
// CHAT Y COMUNIDAD
// ==================================================

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChatScreen(
      legacyBuilder: (_) =>
      const legacy.CommunityScreen(),
    );
  }
}