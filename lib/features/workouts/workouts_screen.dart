import 'package:material_ui/material_ui.dart';

import 'custom_routines_screen.dart';
import 'workouts_legacy_screen.dart' as legacy;

export 'workouts_legacy_screen.dart' hide WorkoutsScreen;

// ==================================================
// MOBILEFITNESS 2.0
// ENTRENAMIENTOS Y RUTINAS PERSONALIZADAS
// ==================================================

class WorkoutsScreen extends StatelessWidget {
  const WorkoutsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomRoutinesScreen(
      legacyBuilder: (_) =>
      const legacy.WorkoutsScreen(),
    );
  }
}