import '../../shared/models/wellness_log.dart';
import 'package:material_ui/material_ui.dart';

import '../life/life_screen.dart';

import 'rewards_legacy_screen.dart' as legacy;

export 'rewards_legacy_screen.dart' hide RewardsScreen;

// ==================================================
// MOBILEFITNESS LIFE
// MASCOTA VIRTUAL Y RECOMPENSAS
// ==================================================

class RewardsScreen extends StatelessWidget {
  final ValueChanged<List<WellnessLog>?>? onOpenStatistics;

  const RewardsScreen({
    super.key,
    this.onOpenStatistics,
  });

  @override
  Widget build(BuildContext context) {
    return LifeScreen(
      legacyBuilder: (_) =>
          legacy.RewardsScreen(
            onOpenStatistics: onOpenStatistics,
          ),
    );
  }
}
