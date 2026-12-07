import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/app_preferences.dart';
import '../../core/services/firestore_service.dart';
import '../../shared/models/wellness_log.dart';

import 'rewards_models.dart';

const _violet = Color(0xFF6546ED);
const _gold = Color(0xFFC38C35);
const _green = Color(0xFF328A68);

enum _RewardsTab { home, badges, challenges, garden, history }

Color _readable(BuildContext context, Color color) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, 0.45)!
      : color;
}

IconData _badgeIcon(String id) {
  return switch (id) {
    'first_step' => Icons.star_rounded,
    'three_days' => Icons.spa_rounded,
    'seven_days' => Icons.local_fire_department_rounded,
    'fourteen_days' => Icons.workspace_premium_rounded,
    'water' => Icons.water_drop_rounded,
    'workout' => Icons.fitness_center_rounded,
    'nutrition' => Icons.restaurant_rounded,
    'sleep' => Icons.nights_stay_rounded,
    'habit' => Icons.task_alt_rounded,
    'explorer' => Icons.explore_rounded,
    'balance' => Icons.balance_rounded,
    'experience' => Icons.emoji_events_rounded,
    _ => Icons.flag_rounded,
  };
}

Color _badgeColor(String id) {
  return switch (id) {
    'first_step' => _gold,
    'three_days' => _green,
    'seven_days' => const Color(0xFFC46D36),
    'fourteen_days' => _violet,
    'water' => const Color(0xFF287FD4),
    'workout' => _violet,
    'nutrition' => _green,
    'sleep' => const Color(0xFF6867C2),
    'habit' => const Color(0xFF258574),
    'explorer' => const Color(0xFF437BC1),
    'balance' => const Color(0xFFAB5A8E),
    'experience' => _gold,
    _ => _violet,
  };
}

// ==================================================
// CENTRO DE RECOMPENSAS
// ==================================================

class RewardsScreen extends StatefulWidget {
  final ValueChanged<List<WellnessLog>?>? onOpenStatistics;

  const RewardsScreen({super.key, this.onOpenStatistics});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  final _service = FirestoreService();

  final _preferences = AppPreferences.instance;

  final _storage = SharedPreferencesAsync();

  final String? _uid = FirebaseAuth.instance.currentUser?.uid;

  StreamSubscription<User?>? _authSubscription;

  Stream<List<WellnessLog>>? _stream;

  _RewardsTab _tab = _RewardsTab.home;

  GardenStyle _style = GardenStyle.natural;

  bool _styleLoading = true;
  bool _styleSaving = false;
  bool _sessionInvalid = false;

  bool get _authorized =>
      !_sessionInvalid &&
      _uid != null &&
      FirebaseAuth.instance.currentUser?.uid == _uid;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations || _preferences.reduceMotion;

  String get _styleKey => 'mf_rewards_garden_style_v1_$_uid';

  @override
  void initState() {
    super.initState();

    if (_authorized) {
      _stream = _service.watchLogs();
    }

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted || user?.uid == _uid) return;

      setState(() {
        _sessionInvalid = true;
        _stream = null;
      });
    });

    _loadStyle();
  }

  Future<void> _loadStyle() async {
    try {
      if (!_authorized) return;

      final saved = await _storage.getString(_styleKey);

      if (!mounted || !_authorized) return;

      setState(() {
        _style = GardenStyle.values.firstWhere(
          (style) => style.name == saved,
          orElse: () => GardenStyle.natural,
        );
      });
    } catch (_) {
      _message('No se pudo recuperar el estilo del jardín.');
    } finally {
      if (mounted) {
        setState(() => _styleLoading = false);
      }
    }
  }

  Future<void> _changeStyle(GardenStyle style, RewardsProgress progress) async {
    if (!_authorized ||
        _styleLoading ||
        _styleSaving ||
        !progress.canUseStyle(style)) {
      return;
    }

    setState(() => _styleSaving = true);

    try {
      await _storage.setString(_styleKey, style.name);

      if (!mounted || !_authorized) return;

      setState(() => _style = style);

      _haptic();
    } catch (_) {
      _message('No se pudo guardar el estilo.');
    } finally {
      if (mounted) {
        setState(() => _styleSaving = false);
      }
    }
  }

  void _haptic() {
    if (_preferences.haptics) {
      HapticFeedback.selectionClick();
    }
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _retry() {
    if (!_authorized) return;

    setState(() {
      _stream = _service.watchLogs();
    });
  }

  void _select(_RewardsTab tab) {
    if (_tab == tab) return;

    _haptic();

    setState(() => _tab = tab);
  }

  RewardsProgress _calculate(List<WellnessLog> logs) {
    return RewardsProgress.calculate(
      logs.map(
        (log) => RewardRecord(
          day: log.day,
          kind: log.kind.name,
          label: log.label,
          value: log.value,
        ),
      ),
      now: DateTime.now(),
    );
  }

  String _displayDate(String date) {
    final parsed = rewardParseDate(date);

    if (parsed == null) return date;

    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }

  Widget _heading(String title, {String? subtitle}) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 7),
          Text(subtitle, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }

  Widget _card(Widget child) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    );
  }

  Widget _progressBar(double progress, {Color? color}) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0).toDouble()),
      duration: _reduced ? Duration.zero : const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return LinearProgressIndicator(
          value: value,
          color: color ?? _violet,
          minHeight: 8,
          borderRadius: BorderRadius.circular(20),
        );
      },
    );
  }

  // ================================================
  // NAVEGACIÓN
  // ================================================

  Widget _tabs() {
    const labels = ['Resumen', 'Insignias', 'Desafíos', 'Jardín', 'Historial'];

    const icons = [
      Icons.dashboard_outlined,
      Icons.workspace_premium_outlined,
      Icons.flag_outlined,
      Icons.eco_outlined,
      Icons.history_rounded,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      child: Row(
        children: [
          for (var index = 0; index < _RewardsTab.values.length; index++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(icons[index], size: 18),
                label: Text(labels[index]),
                selected: _tab == _RewardsTab.values[index],
                onSelected: (_) {
                  _select(_RewardsTab.values[index]);
                },
              ),
            ),
        ],
      ),
    );
  }

  // ================================================
  // TARJETA DE NIVEL
  // ================================================

  Widget _levelCard(RewardsProgress progress) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7551CC), Color(0xFF41499F)],
        ),
        boxShadow: [
          BoxShadow(
            color: _violet.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 83,
                height: 100,
                child: CustomPaint(
                  painter: const _MedalPainter(color: _gold, unlocked: true),
                  child: const Center(
                    child: Padding(
                      padding: EdgeInsets.only(top: 25),
                      child: Icon(
                        Icons.star_rounded,
                        color: Color(0xFFFFF0BF),
                        size: 35,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NIVEL ${progress.level}',
                      style: const TextStyle(
                        color: Color(0xFFE9E2FF),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      progress.levelTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: progress.experience.toDouble(),
                      ),
                      duration: _reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 700),
                      builder: (context, value, child) {
                        return Text(
                          '${value.round()} XP',
                          style: const TextStyle(
                            color: Color(0xFFE9E2FF),
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress.levelProgress),
            duration: _reduced
                ? Duration.zero
                : const Duration(milliseconds: 700),
            builder: (context, value, child) {
              return LinearProgressIndicator(
                value: value,
                color: const Color(0xFFE7D9FF),
                backgroundColor: Colors.white.withValues(alpha: 0.20),
                minHeight: 9,
                borderRadius: BorderRadius.circular(20),
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            '${progress.experienceToNextLevel} XP '
            'para el siguiente nivel del período.',
            style: const TextStyle(color: Color(0xFFE9E2FF), fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ================================================
  // INDICADORES GENERALES
  // ================================================

  Widget _metric(String title, String value, IconData icon, Color color) {
    final theme = Theme.of(context);

    return _card(
      Column(
        children: [
          Icon(icon, color: _readable(context, color), size: 27),
          const SizedBox(height: 10),
          Text(
            value,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _metrics(RewardsProgress progress) {
    final cards = [
      _metric(
        'Días registrados',
        '${progress.activeDays}',
        Icons.calendar_today_rounded,
        _violet,
      ),
      _metric(
        'Insignias',
        '${progress.history.length}/${RewardCatalog.badges.length}',
        Icons.workspace_premium_rounded,
        _gold,
      ),
      _metric(
        'XP de hoy',
        '+${progress.todayExperience}',
        Icons.bolt_rounded,
        _green,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 300 &&
                MediaQuery.textScalerOf(context).scale(16) <= 20
            ? 3
            : 1;

        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  // ================================================
  // INSIGNIAS
  // ================================================

  Future<void> _badgeDetails(RewardAchievement achievement) async {
    final definition = achievement.definition;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(definition.title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Medal(
                  icon: _badgeIcon(definition.id),
                  color: _badgeColor(definition.id),
                  unlocked: achievement.unlocked,
                  reducedMotion: _reduced,
                  size: 110,
                ),
                const SizedBox(height: 18),
                Text(definition.description, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Text(
                  '${achievement.current.clamp(0, definition.target)}'
                  ' / ${definition.target}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                _progressBar(achievement.progress),
                const SizedBox(height: 14),
                Text(
                  achievement.unlocked
                      ? 'Desbloqueada el '
                            '${_displayDate(achievement.unlockedDate!)}'
                      : 'Todavía no desbloqueada.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  Widget _badgeCard(RewardAchievement achievement) {
    final definition = achievement.definition;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _badgeDetails(achievement),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _Medal(
                icon: _badgeIcon(definition.id),
                color: _badgeColor(definition.id),
                unlocked: achievement.unlocked,
                reducedMotion: _reduced,
                size: 65,
              ),
              const SizedBox(height: 10),
              Text(
                definition.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              _progressBar(
                achievement.progress,
                color: _badgeColor(definition.id),
              ),
              const SizedBox(height: 7),
              Text(
                achievement.unlocked
                    ? 'Conseguida'
                    : '${achievement.current.clamp(0, definition.target)}'
                          '/${definition.target}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badgeGrid(List<RewardAchievement> achievements) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;

        final columns = largeText
            ? 1
            : constraints.maxWidth >= 300
            ? 3
            : 2;

        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final achievement in achievements)
              SizedBox(width: width, child: _badgeCard(achievement)),
          ],
        );
      },
    );
  }

  Widget _badges(RewardsProgress progress) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Mi colección',
          subtitle: 'Descubre las insignias del período actual.',
        ),
        const SizedBox(height: 18),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${progress.history.length} de '
                '${RewardCatalog.badges.length} insignias',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _progressBar(
                progress.history.length / RewardCatalog.badges.length,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _badgeGrid(progress.achievements),
      ],
    );
  }

  // ================================================
  // DESAFÍOS PERSONALES
  // ================================================

  Widget _challengeCard(RewardAchievement challenge) {
    final definition = challenge.definition;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: _violet.withValues(alpha: 0.12),
                child: Icon(
                  challenge.unlocked
                      ? Icons.check_circle_rounded
                      : Icons.flag_rounded,
                  color: _readable(
                    context,
                    challenge.unlocked ? _green : _violet,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  definition.title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(definition.description),
          const SizedBox(height: 16),
          _progressBar(
            challenge.progress,
            color: challenge.unlocked ? _green : _violet,
          ),
          const SizedBox(height: 10),
          Text(
            challenge.unlocked
                ? 'Desafío completado'
                : '${challenge.current.clamp(0, definition.target)}'
                      ' de ${definition.target}',
            style: TextStyle(
              color: _readable(context, challenge.unlocked ? _green : _violet),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _challenges(RewardsProgress progress) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Desafíos personales',
          subtitle: 'Actividades opcionales para celebrar tus avances.',
        ),
        const SizedBox(height: 18),
        for (final challenge in progress.challenges) ...[
          _challengeCard(challenge),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 10),
        const Text(
          'No necesitas completar todos los desafíos. '
          'Tu bienestar está por encima de las recompensas.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  // ================================================
  // JARDÍN VIRTUAL
  // ================================================

  Widget _gardenArtwork(RewardsProgress progress) {
    final style = progress.canUseStyle(_style) ? _style : GardenStyle.natural;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: 1.5,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${progress.gardenStage}-${style.name}'),
          tween: Tween<double>(begin: _reduced ? 1 : 0, end: 1),
          duration: _reduced
              ? Duration.zero
              : const Duration(milliseconds: 850),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            return CustomPaint(
              painter: _GardenPainter(
                stage: progress.gardenStage,
                style: style,
                appearance: value,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _gardenCard(RewardsProgress progress) {
    final next = progress.nextGardenTarget;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _gardenArtwork(progress),
          const SizedBox(height: 18),
          Text(
            progress.gardenTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 7),
          Text('Etapa ${progress.gardenStage + 1} de 5'),
          const SizedBox(height: 14),
          _progressBar(
            next == null ? 1.0 : progress.activeDays / next,
            color: _green,
          ),
          const SizedBox(height: 10),
          Text(
            next == null
                ? 'Has alcanzado la etapa máxima.'
                : 'Próxima etapa: $next días con registros.',
          ),
        ],
      ),
    );
  }

  Widget _styleTile(GardenStyle style, RewardsProgress progress) {
    final unlocked = progress.canUseStyle(style);

    final effectiveStyle = progress.canUseStyle(_style)
        ? _style
        : GardenStyle.natural;

    final selected = effectiveStyle == style;

    final icon = switch (style) {
      GardenStyle.natural => Icons.forest_rounded,
      GardenStyle.sunset => Icons.wb_twilight_rounded,
      GardenStyle.night => Icons.nights_stay_rounded,
    };

    final color = switch (style) {
      GardenStyle.natural => _green,
      GardenStyle.sunset => const Color(0xFFC47743),
      GardenStyle.night => const Color(0xFF6867C2),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: color.withValues(alpha: 0.13),
          child: Icon(
            unlocked ? icon : Icons.lock_outline_rounded,
            color: _readable(context, color),
          ),
        ),
        title: Text(
          style.label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          unlocked
              ? selected
                    ? 'Estilo seleccionado'
                    : 'Disponible'
              : 'Desbloquea con ${style.requiredDays} días',
        ),
        trailing: Icon(
          selected
              ? Icons.check_circle_rounded
              : unlocked
              ? Icons.chevron_right_rounded
              : Icons.lock_outline_rounded,
          color: _readable(context, color),
        ),
        onTap: unlocked && !selected && !_styleLoading && !_styleSaving
            ? () => _changeStyle(style, progress)
            : null,
      ),
    );
  }

  Widget _garden(RewardsProgress progress) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Mi jardín del bienestar',
          subtitle: 'Un espacio que representa tu actividad reciente.',
        ),
        const SizedBox(height: 18),
        _gardenCard(progress),
        const SizedBox(height: 24),
        _heading(
          'Personaliza tu jardín',
          subtitle: 'Elige entre los estilos que hayas desbloqueado.',
        ),
        const SizedBox(height: 14),
        if (_styleLoading || _styleSaving) const LinearProgressIndicator(),
        for (final style in GardenStyle.values) _styleTile(style, progress),
        const SizedBox(height: 20),
        const Text(
          'El estilo seleccionado se guarda en este teléfono. '
          'El crecimiento y la disponibilidad de estilos '
          'se recalculan con los registros del período.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  // ================================================
  // HISTORIAL
  // ================================================

  Widget _history(RewardsProgress progress) {
    final history = progress.history;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Historial de logros',
          subtitle:
              'Fechas en las que alcanzaste los objetivos '
              'según los registros disponibles.',
        ),
        const SizedBox(height: 18),
        if (history.isEmpty)
          _card(
            const Column(
              children: [
                Icon(Icons.workspace_premium_outlined, size: 46),
                SizedBox(height: 14),
                Text(
                  'Todavía no tienes insignias desbloqueadas.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (final achievement in history)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                leading: SizedBox(
                  width: 48,
                  height: 55,
                  child: _Medal(
                    icon: _badgeIcon(achievement.definition.id),
                    color: _badgeColor(achievement.definition.id),
                    unlocked: true,
                    reducedMotion: _reduced,
                    size: 45,
                  ),
                ),
                title: Text(
                  achievement.definition.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(_displayDate(achievement.unlockedDate!)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _badgeDetails(achievement),
              ),
            ),
        const SizedBox(height: 18),
        _heading('Experiencia por día'),
        const SizedBox(height: 12),
        if (progress.days.isEmpty)
          const Text('No hay registros elegibles.')
        else
          for (final day in progress.days.reversed)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  Icons.bolt_rounded,
                  color: _readable(context, _violet),
                ),
                title: Text(_displayDate(day.date)),
                subtitle: Text('${day.categories.length} categorías'),
                trailing: Text(
                  '+${day.experience} XP',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
      ],
    );
  }

  // ================================================
  // PANTALLA PRINCIPAL
  // ================================================

  Widget _periodInformation(RewardsProgress progress, int loadedRecords) {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline_rounded),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Acerca de tu progreso',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${_displayDate(progress.startDate)}'
            ' – ${_displayDate(progress.endDate)}',
          ),
          const SizedBox(height: 8),
          const Text(
            'La experiencia se calcula a partir de los '
            'registros disponibles de los últimos 30 días. '
            'Los niveles, insignias y etapas pueden cambiar '
            'si se eliminan registros o salen del período.',
          ),
          if (loadedRecords >= 300) ...[
            const SizedBox(height: 10),
            const Text(
              'Se alcanzó el límite actual de 300 registros. '
              'Es posible que parte del historial no esté incluida.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'La experiencia no depende de tu peso, '
            'intensidad de entrenamiento ni información médica.',
          ),
        ],
      ),
    );
  }

  Widget _home(RewardsProgress progress, List<WellnessLog> logs) {
    final theme = Theme.of(context);

    final badges = progress.achievements;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        Text(
          'MOBILEFITNESS REWARDS',
          style: TextStyle(
            color: _readable(context, _violet),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text('Cada avance cuenta.', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('Celebra el tiempo que dedicas a tu bienestar.'),
        const SizedBox(height: 22),
        _levelCard(progress),
        const SizedBox(height: 18),
        _metrics(progress),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: _heading('Tus insignias')),
            TextButton(
              onPressed: () => _select(_RewardsTab.badges),
              child: const Text('Ver todas'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _badgeGrid(badges.take(6).toList()),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: _heading('Mi jardín')),
            TextButton(
              onPressed: () => _select(_RewardsTab.garden),
              child: const Text('Personalizar'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _gardenCard(progress),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: _heading('Desafíos personales')),
            TextButton(
              onPressed: () => _select(_RewardsTab.challenges),
              child: const Text('Ver todos'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _challengeCard(progress.challenges.first),
        const SizedBox(height: 20),
        if (widget.onOpenStatistics != null)
          OutlinedButton.icon(
            onPressed: () {
              widget.onOpenStatistics!(logs);
            },
            icon: const Icon(Icons.analytics_outlined),
            label: const Text('Ver estadísticas completas'),
          ),
        const SizedBox(height: 20),
        _periodInformation(progress, logs.length),
      ],
    );
  }

  Widget _content(RewardsProgress progress, List<WellnessLog> logs) {
    return switch (_tab) {
      _RewardsTab.home => _home(progress, logs),
      _RewardsTab.badges => _badges(progress),
      _RewardsTab.challenges => _challenges(progress),
      _RewardsTab.garden => _garden(progress),
      _RewardsTab.history => _history(progress),
    };
  }

  Widget _error() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48),
            const SizedBox(height: 16),
            const Text(
              'No se pudo cargar tu progreso.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mis logros')),
        body: const Center(child: Text('Debes iniciar sesión nuevamente.')),
      );
    }

    return StreamBuilder<List<WellnessLog>>(
      stream: _stream,
      builder: (context, snapshot) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Mis logros'),
            actions: [
              if (widget.onOpenStatistics != null)
                IconButton(
                  tooltip: 'Estadísticas completas',
                  onPressed: () {
                    widget.onOpenStatistics!(snapshot.data);
                  },
                  icon: const Icon(Icons.analytics_outlined),
                ),
              IconButton(
                tooltip: 'Actualizar',
                onPressed: _retry,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                _tabs(),
                Expanded(
                  child: snapshot.hasError
                      ? _error()
                      : !snapshot.hasData
                      ? const Center(child: CircularProgressIndicator())
                      : AnimatedSwitcher(
                          duration: _reduced
                              ? Duration.zero
                              : const Duration(milliseconds: 250),
                          child: KeyedSubtree(
                            key: ValueKey(_tab),
                            child: _content(
                              _calculate(snapshot.data!),
                              snapshot.data!,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _authSubscription?.cancel();

    super.dispose();
  }
}

// ==================================================
// MEDALLA ANIMADA
// ==================================================

class _Medal extends StatelessWidget {
  final IconData icon;
  final Color color;
  final bool unlocked;
  final bool reducedMotion;
  final double size;

  const _Medal({
    required this.icon,
    required this.color,
    required this.unlocked,
    required this.reducedMotion,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(unlocked),
      tween: Tween<double>(
        begin: unlocked && !reducedMotion ? 0.70 : 1,
        end: 1,
      ),
      duration: unlocked && !reducedMotion
          ? const Duration(milliseconds: 550)
          : Duration.zero,
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.scale(scale: value, child: child);
      },
      child: SizedBox(
        width: size,
        height: size * 1.14,
        child: CustomPaint(
          painter: _MedalPainter(color: color, unlocked: unlocked),
          child: Center(
            child: Padding(
              padding: EdgeInsets.only(top: size * 0.30),
              child: Icon(
                unlocked ? icon : Icons.lock_rounded,
                color: unlocked ? Colors.white : const Color(0xFF767D90),
                size: size * 0.40,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==================================================
// DIBUJO DE MEDALLA CON PROFUNDIDAD
// ==================================================

class _MedalPainter extends CustomPainter {
  final Color color;
  final bool unlocked;

  const _MedalPainter({required this.color, required this.unlocked});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    canvas.save();
    canvas.scale(size.width / 100, size.height / 114);

    final base = unlocked ? color : const Color(0xFFA4A9B8);

    final light = Color.lerp(base, Colors.white, 0.45)!;

    final dark = Color.lerp(base, const Color(0xFF24263B), 0.30)!;

    final ribbonLeft = Path()
      ..moveTo(22, 5)
      ..lineTo(42, 5)
      ..lineTo(62, 52)
      ..lineTo(43, 63)
      ..close();

    final ribbonRight = Path()
      ..moveTo(58, 5)
      ..lineTo(78, 5)
      ..lineTo(58, 63)
      ..lineTo(40, 52)
      ..close();

    canvas.drawPath(ribbonLeft, Paint()..color = dark);

    canvas.drawPath(ribbonRight, Paint()..color = light);

    const center = Offset(50, 74);

    canvas.drawCircle(const Offset(50, 78), 33, Paint()..color = dark);

    canvas.drawCircle(
      center,
      33,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, base, dark],
        ).createShader(Rect.fromCircle(center: center, radius: 33)),
    );

    canvas.drawCircle(
      center,
      25,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.50)
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 29),
      3.3,
      1.2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MedalPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.unlocked != unlocked;
  }
}

// ==================================================
// JARDÍN VECTORIAL
// ==================================================

class _GardenPainter extends CustomPainter {
  final int stage;
  final GardenStyle style;
  final double appearance;

  const _GardenPainter({
    required this.stage,
    required this.style,
    required this.appearance,
  });

  Color get _skyTop => switch (style) {
    GardenStyle.natural => const Color(0xFFD9EDE9),
    GardenStyle.sunset => const Color(0xFFF2B7A0),
    GardenStyle.night => const Color(0xFF202C56),
  };

  Color get _skyBottom => switch (style) {
    GardenStyle.natural => const Color(0xFFF2F5DE),
    GardenStyle.sunset => const Color(0xFFF9E0BA),
    GardenStyle.night => const Color(0xFF626C9C),
  };

  Color get _hill => switch (style) {
    GardenStyle.natural => const Color(0xFFBDDCC4),
    GardenStyle.sunset => const Color(0xFFD8B698),
    GardenStyle.night => const Color(0xFF495779),
  };

  Color get _ground => switch (style) {
    GardenStyle.natural => const Color(0xFF8FC39D),
    GardenStyle.sunset => const Color(0xFFB7B58C),
    GardenStyle.night => const Color(0xFF394F65),
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    canvas.save();

    canvas.scale(size.width / 320, size.height / 220);

    const area = Rect.fromLTWH(0, 0, 320, 220);

    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_skyTop, _skyBottom],
        ).createShader(area),
    );

    if (style == GardenStyle.night) {
      canvas.drawCircle(
        const Offset(263, 43),
        20,
        Paint()..color = const Color(0xFFECE5FF),
      );

      const stars = [
        Offset(25, 24),
        Offset(58, 49),
        Offset(96, 19),
        Offset(145, 30),
        Offset(211, 17),
        Offset(294, 71),
        Offset(230, 88),
        Offset(75, 83),
      ];

      for (final star in stars) {
        canvas.drawCircle(star, 1.8, Paint()..color = const Color(0xFFECE5FF));
      }
    } else {
      canvas.drawCircle(
        const Offset(265, 43),
        22,
        Paint()..color = const Color(0xFFFFE4A5),
      );
    }

    final hills = Path()
      ..moveTo(0, 165)
      ..quadraticBezierTo(76, 99, 155, 160)
      ..quadraticBezierTo(240, 190, 320, 136)
      ..lineTo(320, 220)
      ..lineTo(0, 220)
      ..close();

    canvas.drawPath(hills, Paint()..color = _hill);

    final ground = Path()
      ..moveTo(0, 193)
      ..quadraticBezierTo(72, 150, 164, 181)
      ..quadraticBezierTo(245, 191, 320, 162)
      ..lineTo(320, 220)
      ..lineTo(0, 220)
      ..close();

    canvas.drawPath(ground, Paint()..color = _ground);

    canvas.drawOval(
      const Rect.fromLTWH(76, 187, 168, 23),
      Paint()..color = Colors.black.withValues(alpha: 0.10),
    );

    // Animación de aparición anclada al suelo.
    canvas.save();

    canvas.translate(160, 195);

    final scale = 0.82 + appearance * 0.18;

    canvas.scale(scale);

    final stemPaint = Paint()
      ..color = const Color(0xFF48835D)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (stage == 0) {
      canvas.drawOval(
        const Rect.fromLTWH(-10, -8, 20, 12),
        Paint()..color = const Color(0xFFA17A4D),
      );
    } else if (stage <= 2) {
      final height = stage == 1 ? 48.0 : 90.0;

      final stem = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(-12, -25, 0, -height);

      canvas.drawPath(stem, stemPaint);

      _leaf(
        canvas,
        Offset(-16, -height * 0.65),
        -0.45,
        const Color(0xFF6EAD82),
      );

      _leaf(canvas, Offset(16, -height), 0.45, const Color(0xFF92C49A));

      if (stage == 2) {
        _leaf(canvas, const Offset(-18, -78), -0.40, const Color(0xFF6AA57D));
      }
    } else {
      final trunk = Paint()
        ..color = const Color(0xFF886B4C)
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(Offset.zero, const Offset(0, -115), trunk);

      canvas.drawLine(const Offset(0, -67), const Offset(-36, -100), trunk);

      canvas.drawLine(const Offset(0, -52), const Offset(38, -87), trunk);

      canvas.drawCircle(
        const Offset(0, -127),
        40,
        Paint()..color = const Color(0xFF6CAC83),
      );

      canvas.drawCircle(
        const Offset(-39, -93),
        32,
        Paint()..color = const Color(0xFF7FB991),
      );

      canvas.drawCircle(
        const Offset(37, -93),
        35,
        Paint()..color = const Color(0xFF8CC69C),
      );

      canvas.drawCircle(
        const Offset(-4, -147),
        22,
        Paint()..color = const Color(0xFFA2D0A5),
      );

      if (stage == 4) {
        const flowers = [
          Offset(-40, -110),
          Offset(-9, -141),
          Offset(20, -119),
          Offset(33, -83),
          Offset(-15, -94),
          Offset(-67, -4),
          Offset(49, -5),
          Offset(76, 1),
        ];

        for (final flower in flowers) {
          _flower(canvas, flower);
        }
      }
    }

    canvas.restore();
    canvas.restore();
  }

  void _leaf(Canvas canvas, Offset center, double angle, Color color) {
    canvas.save();

    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    canvas.drawOval(
      const Rect.fromLTWH(-18, -8, 36, 16),
      Paint()..color = color,
    );

    canvas.restore();
  }

  void _flower(Canvas canvas, Offset center) {
    final petals = Paint()..color = const Color(0xFFF3C5D6);

    canvas.drawCircle(center, 5.5, petals);

    canvas.drawCircle(center + const Offset(3, 3), 4, petals);

    canvas.drawCircle(center + const Offset(-3, 3), 4, petals);

    canvas.drawCircle(center, 2.3, Paint()..color = const Color(0xFFE5AF52));
  }

  @override
  bool shouldRepaint(covariant _GardenPainter oldDelegate) {
    return oldDelegate.stage != stage ||
        oldDelegate.style != style ||
        oldDelegate.appearance != appearance;
  }
}
