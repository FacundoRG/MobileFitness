import 'package:material_ui/material_ui.dart';

import 'personal_events_screen.dart';
import 'planner_legacy_screen.dart' as legacy;

export 'planner_legacy_screen.dart' hide PlannerScreen;

// ==================================================
// MOBILEFITNESS 2.0
// CALENDARIO Y ORGANIZACION PERSONAL
// ==================================================

class PlannerScreen extends StatelessWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PersonalEventsScreen(
      legacyBuilder: (_) =>
      const legacy.PlannerScreen(),
    );
  }
}