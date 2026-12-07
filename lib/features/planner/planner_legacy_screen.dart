import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/services/app_preferences.dart';
import '../../shared/models/wellness_log.dart';
import '../../shared/widgets/wellness_overview_screen.dart';

import '../nutrition/nutrition_screen.dart';
import '../settings/settings_screen.dart';
import '../steps/steps_screen.dart';
import '../wellness/wellness_center_screen.dart';
import '../workouts/workouts_screen.dart';

import 'planner_models.dart';
import 'planner_storage.dart';

const _violet = Color(0xFF6546ED);

const _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const _days = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

final _firstDate = DateTime(2000);
final _lastDate = DateTime(2100, 12, 31);

String _formatDate(DateTime date) {
  return '${date.day} de ${_months[date.month - 1]}';
}

Color _categoryColor(PlannerCategory category) {
  return switch (category) {
    PlannerCategory.workout => const Color(0xFF7955D9),
    PlannerCategory.nutrition => const Color(0xFF328A68),
    PlannerCategory.water => const Color(0xFF287FD4),
    PlannerCategory.activity => const Color(0xFFBC652D),
    PlannerCategory.sleep => const Color(0xFF6867C2),
    PlannerCategory.wellness => const Color(0xFFB45B92),
    PlannerCategory.habit => const Color(0xFF258574),
    PlannerCategory.personal => const Color(0xFF69758F),
  };
}

IconData _categoryIcon(PlannerCategory category) {
  return switch (category) {
    PlannerCategory.workout => Icons.fitness_center_rounded,
    PlannerCategory.nutrition => Icons.restaurant_rounded,
    PlannerCategory.water => Icons.water_drop_rounded,
    PlannerCategory.activity => Icons.directions_walk_rounded,
    PlannerCategory.sleep => Icons.bedtime_rounded,
    PlannerCategory.wellness => Icons.spa_outlined,
    PlannerCategory.habit => Icons.task_alt_rounded,
    PlannerCategory.personal => Icons.event_note_rounded,
  };
}

Color _readable(BuildContext context, Color color) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, 0.45)!
      : color;
}

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  final _preferences = AppPreferences.instance;

  final String? _uid = FirebaseAuth.instance.currentUser?.uid;

  PlannerStorage? _storage;

  PlannerData _data = const PlannerData();

  DateTime _selectedDate = plannerDateOnly(DateTime.now());

  StreamSubscription<User?>? _authSubscription;
  Timer? _timer;

  bool _loading = true;
  bool _saving = false;
  bool _error = false;
  bool _sessionInvalid = false;

  int _lastMinute = -1;

  final Set<String> _seenReminders = {};

  bool get _authorized =>
      !_sessionInvalid &&
      _uid != null &&
      FirebaseAuth.instance.currentUser?.uid == _uid;

  bool get _canEdit =>
      _authorized && !_loading && !_saving && !_error && _storage != null;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations || _preferences.reduceMotion;

  Color get _accent => _readable(context, _violet);

  DateTime get _today => plannerDateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();

    if (_authorized) {
      _storage = PlannerStorage.forCurrentUser();
    }

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted || user?.uid == _uid) return;

      setState(() {
        _sessionInvalid = true;
        _data = const PlannerData();
      });
    });

    _load();

    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _checkTime());
  }

  Future<void> _load() async {
    if (!_authorized || _storage == null) {
      if (mounted) {
        setState(() => _loading = false);
      }

      return;
    }

    setState(() {
      _loading = true;
      _error = false;
    });

    try {
      final data = await _storage!.load();

      if (!mounted || !_authorized) return;

      setState(() {
        _data = data;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = true);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<bool> _persist(List<PlannerTask> tasks) async {
    if (!_canEdit) return false;

    setState(() => _saving = true);

    try {
      final data = PlannerData(tasks: List.unmodifiable(tasks));

      await _storage!.save(data);

      if (!mounted || !_authorized) {
        return false;
      }

      setState(() {
        _data = data;
      });

      return true;
    } catch (_) {
      _message('No se pudieron guardar los cambios.');

      return false;
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _message(String text) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _haptic() {
    if (_preferences.haptics) {
      HapticFeedback.selectionClick();
    }
  }

  // ==============================================
  // RECORDATORIOS DENTRO DE LA AGENDA
  // ==============================================

  void _checkTime() {
    if (!mounted || !_authorized) return;

    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }

    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final now = DateTime.now();

    final currentMinute = now.millisecondsSinceEpoch ~/ 60000;

    if (_lastMinute != currentMinute) {
      _lastMinute = currentMinute;

      setState(() {});
    }

    if (_loading || _error || _saving) return;

    final due = <PlannerTask>[];

    for (final task in _data.tasksFor(now)) {
      if (!task.reminder || task.isCompleted(now)) {
        continue;
      }

      final time = task.timeOn(now);

      final elapsed = now.difference(time);

      if (elapsed.isNegative || elapsed >= const Duration(minutes: 5)) {
        continue;
      }

      final reminderKey =
          '${task.id}|${plannerDateKey(now)}|'
          '${task.formattedTime}';

      if (_seenReminders.add(reminderKey)) {
        due.add(task);
      }
    }

    if (due.isEmpty) return;

    _haptic();

    _message(
      due.length == 1
          ? 'Tienes una actividad programada para ahora.'
          : 'Tienes ${due.length} actividades programadas.',
    );
  }

  // ==============================================
  // NAVEGACIÓN Y CALENDARIO
  // ==============================================

  void _selectDate(DateTime date) {
    if (date.isBefore(_firstDate) || date.isAfter(_lastDate)) {
      return;
    }

    _haptic();

    setState(() {
      _selectedDate = plannerDateOnly(date);
    });
  }

  void _changeWeek(int direction) {
    _selectDate(
      DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day + direction * 7,
      ),
    );
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: _firstDate,
      lastDate: _lastDate,
      helpText: 'Seleccionar fecha',
      cancelText: 'Cancelar',
      confirmText: 'Seleccionar',
    );

    if (!mounted || date == null) return;

    _selectDate(date);
  }

  Future<void> _open(Widget screen) async {
    if (!_authorized) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  Future<void> _openModule(PlannerCategory category) async {
    final Widget? screen = switch (category) {
      PlannerCategory.workout => const WorkoutsScreen(),

      PlannerCategory.nutrition => const NutritionScreen(),

      PlannerCategory.water => const WellnessOverviewScreen(
        kind: LogKind.water,
      ),

      PlannerCategory.activity => const StepsScreen(),

      PlannerCategory.sleep => const WellnessOverviewScreen(
        kind: LogKind.sleep,
      ),

      PlannerCategory.wellness => const WellnessCenterScreen(
        kind: LogKind.mood,
      ),

      PlannerCategory.habit => const WellnessCenterScreen(kind: LogKind.habit),

      PlannerCategory.personal => null,
    };

    if (screen != null) {
      await _open(screen);
    }
  }

  // ==============================================
  // CREAR Y EDITAR ACTIVIDADES
  // ==============================================

  Future<void> _edit([PlannerTask? task]) async {
    if (!_canEdit) return;

    if (task == null && _data.tasks.length >= 40) {
      _message('Has alcanzado el límite de 40 actividades.');
      return;
    }

    final result = await Navigator.push<PlannerTask>(
      context,
      MaterialPageRoute(
        builder: (_) => _PlannerEditor(task: task, selectedDate: _selectedDate),
      ),
    );

    if (!mounted || result == null || !_authorized) {
      return;
    }

    final updated = [..._data.tasks];

    final index = updated.indexWhere((item) => item.id == result.id);

    if (index >= 0) {
      updated[index] = result;
    } else {
      updated.add(result);
    }

    if (await _persist(updated)) {
      _message('Actividad guardada.');
    }
  }

  Future<void> _toggle(PlannerTask task) async {
    if (!_canEdit || _selectedDate.isAfter(_today)) {
      return;
    }

    final date = _selectedDate;

    if (!task.occursOn(date)) return;

    final updated = _data.tasks.map((item) {
      return item.id == task.id ? item.toggleCompletion(date) : item;
    }).toList();

    if (await _persist(updated)) {
      _haptic();
    }
  }

  Future<void> _delete(PlannerTask task) async {
    if (!_canEdit) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar actividad'),
        content: Text(
          '¿Deseas eliminar "${task.title}"? '
          'También se eliminarán sus repeticiones '
          'y su historial de cumplimiento en la agenda.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    await _persist(_data.tasks.where((item) => item.id != task.id).toList());
  }

  // ==============================================
  // ENCABEZADO
  // ==============================================

  Widget _header() {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MOBILEFITNESS PLANNER',
                style: TextStyle(
                  color: _accent,
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text('Mi jornada', style: theme.textTheme.headlineLarge),
              const SizedBox(height: 6),
              const Text('Organiza tu bienestar a tu ritmo.'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 65,
          height: 65,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            color: _violet.withValues(alpha: 0.12),
          ),
          child: Icon(Icons.calendar_month_rounded, color: _accent, size: 34),
        ),
      ],
    );
  }

  // ==============================================
  // CALENDARIO SEMANAL
  // ==============================================

  Widget _calendar() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final monday = plannerWeekStart(_selectedDate);

    final sunday = DateTime(monday.year, monday.month, monday.day + 6);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Semana anterior',
                  onPressed: () => _changeWeek(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '${monday.day} ${_months[monday.month - 1]}'
                    ' – ${sunday.day} '
                    '${_months[sunday.month - 1]}\n'
                    '${monday.year == sunday.year ? monday.year : '${monday.year}/${sunday.year}'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Semana siguiente',
                  onPressed: () => _changeWeek(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = ((constraints.maxWidth - 36) / 7)
                    .clamp(48.0, 80.0)
                    .toDouble();

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int index = 0; index < 7; index++)
                        Padding(
                          padding: EdgeInsets.only(right: index == 6 ? 0 : 6),
                          child: _dayCard(
                            DateTime(
                              monday.year,
                              monday.month,
                              monday.day + index,
                            ),
                            width,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => _selectDate(_today),
                  icon: const Icon(Icons.today_rounded),
                  label: const Text('Hoy'),
                ),
                TextButton.icon(
                  onPressed: _pickDate,
                  icon: Icon(
                    Icons.calendar_month_outlined,
                    color: scheme.primary,
                  ),
                  label: const Text('Elegir fecha'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCard(DateTime date, double width) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final key = plannerDateKey(date);

    final selected = key == plannerDateKey(_selectedDate);

    final today = key == plannerDateKey(_today);

    final hasTasks = _data.tasksFor(date).isNotEmpty;

    final color = selected ? Colors.white : scheme.onSurface;

    return Semantics(
      button: true,
      selected: selected,
      label:
          '${_formatDate(date)}'
          '${today ? ', hoy' : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _selectDate(date),
        child: AnimatedContainer(
          duration: _reduced
              ? Duration.zero
              : const Duration(milliseconds: 220),
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: selected ? _violet : scheme.surface,
            border: Border.all(
              color: today && !selected
                  ? _accent
                  : scheme.outline.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            children: [
              Text(
                _days[date.weekday - 1],
                style: TextStyle(color: color, fontSize: 11),
              ),
              const SizedBox(height: 7),
              Text(
                '${date.day}',
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasTasks
                      ? selected
                            ? Colors.white
                            : _accent
                      : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================================
  // PROGRESO DIARIO
  // ==============================================

  Widget _progressCard(List<PlannerTask> tasks) {
    final completed = tasks
        .where((task) => task.isCompleted(_selectedDate))
        .length;

    final progress = tasks.isEmpty ? 0.0 : completed / tasks.length;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6950C9), Color(0xFF41479D)],
        ),
        boxShadow: [
          BoxShadow(
            color: _violet.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final text = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tu progreso diario',
                style: TextStyle(color: Color(0xFFE3DCFF), fontSize: 14),
              ),
              const SizedBox(height: 12),
              Text(
                '$completed de ${tasks.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Actividades completadas',
                style: TextStyle(color: Color(0xFFE3DCFF)),
              ),
            ],
          );

          final ring = SizedBox(
            width: 92,
            height: 92,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: _reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: value,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        color: const Color(0xFFE3D9FF),
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: FittedBox(
                        child: Text(
                          '${(value * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          );

          if (constraints.maxWidth < 230 ||
              MediaQuery.textScalerOf(context).scale(16) > 22) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text,
                const SizedBox(height: 20),
                Center(child: ring),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: 12),
              ring,
            ],
          );
        },
      ),
    );
  }

  // ==============================================
  // TARJETAS DE ACTIVIDADES
  // ==============================================

  Widget _taskCard(PlannerTask task) {
    final theme = Theme.of(context);

    final completed = task.isCompleted(_selectedDate);

    final color = _categoryColor(task.category);

    final canComplete = _canEdit && !_selectedDate.isAfter(_today);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  color: _readable(context, color),
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  task.formattedTime,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (task.reminder)
                  Tooltip(
                    message: 'Aviso interno activado',
                    child: Icon(
                      Icons.notifications_none_rounded,
                      color: _readable(context, color),
                      size: 20,
                    ),
                  ),
                PopupMenuButton<String>(
                  enabled: _canEdit,
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        _edit(task);
                        break;
                      case 'delete':
                        _delete(task);
                        break;
                      case 'module':
                        _openModule(task.category);
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    if (task.category != PlannerCategory.personal)
                      const PopupMenuItem(
                        value: 'module',
                        child: Text('Abrir módulo'),
                      ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Editar actividad'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Eliminar actividad'),
                    ),
                  ],
                ),
              ],
            ),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    color: color.withValues(alpha: 0.12),
                  ),
                  child: Icon(
                    _categoryIcon(task.category),
                    color: _readable(context, color),
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          decoration: completed
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        task.category.label,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  value: completed,
                  semanticLabel: 'Completar ${task.title}',
                  onChanged: canComplete ? (_) => _toggle(task) : null,
                ),
              ],
            ),
            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(task.description),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (task.repeat != PlannerRepeat.once)
                  Icon(Icons.repeat_rounded, color: _accent, size: 17),
                Text(task.repeat.label, style: theme.textTheme.bodySmall),
                Text(
                  completed ? 'Completada' : 'Pendiente',
                  style: TextStyle(
                    color: completed
                        ? _readable(context, const Color(0xFF328A68))
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            Icon(Icons.event_available_outlined, color: _accent, size: 48),
            const SizedBox(height: 16),
            Text(
              'Tu día está libre.',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            const Text(
              'Añade las actividades que quieras realizar '
              'o reserva tiempo para descansar.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: _canEdit ? () => _edit() : null,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Añadir actividad'),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================
  // RESUMEN SEMANAL
  // ==============================================

  Widget _weeklySummary() {
    final monday = plannerWeekStart(_selectedDate);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tu semana', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Actividades completadas por día.'),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int index = 0; index < 7; index++)
                  Expanded(
                    child: _weeklyBar(
                      DateTime(monday.year, monday.month, monday.day + index),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _weeklyBar(DateTime date) {
    final scheme = Theme.of(context).colorScheme;

    final tasks = _data.tasksFor(date);
    final completed = _data.completedFor(date);

    final fraction = tasks.isEmpty ? 0.0 : completed / tasks.length;

    return Semantics(
      label:
          '${_formatDate(date)}: '
          '$completed de ${tasks.length}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          children: [
            Text('$completed', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 100,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: fraction),
                  duration: _reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 450),
                  builder: (context, value, child) {
                    return Container(
                      width: double.infinity,
                      height: 6 + 94 * value,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: completed == 0
                            ? scheme.outline.withValues(alpha: 0.20)
                            : _violet.withValues(alpha: 0.85),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _days[date.weekday - 1],
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================
  // ACCESOS RÁPIDOS
  // ==============================================

  Widget _shortcut({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _violet.withValues(alpha: 0.12),
          child: Icon(icon, color: _accent),
        ),
        contentPadding: const EdgeInsets.all(12),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }

  Widget _content() {
    final tasks = _data.tasksFor(_selectedDate);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
      children: [
        _header(),
        const SizedBox(height: 24),
        _calendar(),
        const SizedBox(height: 20),
        if (_loading || _saving) const LinearProgressIndicator(),
        if (_error)
          Card(
            child: ListTile(
              title: const Text('No se pudo cargar tu agenda.'),
              trailing: IconButton(
                tooltip: 'Reintentar',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          ),
        if (!_loading && !_error) ...[
          _progressCard(tasks),
          const SizedBox(height: 24),
          Text(
            'Actividades del '
            '${_formatDate(_selectedDate)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (_selectedDate.isAfter(_today))
            const Text(
              'Puedes planificar actividades futuras. '
              'Podrás completarlas cuando llegue el día.',
            ),
          const SizedBox(height: 14),
          if (tasks.isEmpty)
            _empty()
          else
            for (final task in tasks) _taskCard(task),
          const SizedBox(height: 20),
          _weeklySummary(),
        ],
        const SizedBox(height: 22),
        Text(
          'Organiza tu bienestar',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        _shortcut(
          title: 'Mis hábitos',
          subtitle: 'Abrir el registro de hábitos diarios.',
          icon: Icons.task_alt_rounded,
          onTap: () => _open(const WellnessCenterScreen(kind: LogKind.habit)),
        ),
        _shortcut(
          title: 'Mis entrenamientos',
          subtitle: 'Consulta ejercicios y rutinas.',
          icon: Icons.fitness_center_rounded,
          onTap: () => _open(const WorkoutsScreen()),
        ),
        _shortcut(
          title: 'Plan alimentario',
          subtitle: 'Organiza tus comidas y recetas.',
          icon: Icons.restaurant_rounded,
          onTap: () => _open(const NutritionScreen()),
        ),
        _shortcut(
          title: 'Configuración de recordatorios',
          subtitle: 'Administra los avisos generales.',
          icon: Icons.notifications_none_rounded,
          onTap: () => _open(const SettingsScreen()),
        ),
        const SizedBox(height: 18),
        const Text(
          'La agenda es personal y se guarda localmente. '
          'Completar una actividad aquí no crea un '
          'registro automático de salud o entrenamiento.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mi jornada')),
        body: const Center(child: Text('Debes iniciar sesión nuevamente.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda personal'),
        actions: [
          IconButton(
            tooltip: 'Seleccionar fecha',
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
      floatingActionButton: !_canEdit
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(),
              backgroundColor: _violet,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Añadir actividad'),
            ),
      body: SafeArea(top: false, child: _content()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _authSubscription?.cancel();

    super.dispose();
  }
}

// ==================================================
// EDITOR DE ACTIVIDADES
// ==================================================

class _PlannerEditor extends StatefulWidget {
  final PlannerTask? task;
  final DateTime selectedDate;

  const _PlannerEditor({this.task, required this.selectedDate});

  @override
  State<_PlannerEditor> createState() => _PlannerEditorState();
}

class _PlannerEditorState extends State<_PlannerEditor> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _title;
  late final TextEditingController _description;

  late DateTime _date;
  late TimeOfDay _time;

  late PlannerCategory _category;
  late PlannerRepeat _repeat;

  late bool _reminder;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations ||
      AppPreferences.instance.reduceMotion;

  @override
  void initState() {
    super.initState();

    final task = widget.task;

    _title = TextEditingController(text: task?.title ?? '');

    _description = TextEditingController(text: task?.description ?? '');

    _date = task == null
        ? widget.selectedDate
        : plannerParseDate(task.startDate);

    _time = task == null
        ? TimeOfDay.now()
        : TimeOfDay(hour: task.hour, minute: task.minute);

    _category = task?.category ?? PlannerCategory.personal;

    _repeat = task?.repeat ?? PlannerRepeat.once;

    _reminder = task?.reminder ?? false;
  }

  String get _formattedTime {
    final hour = _time.hour.toString().padLeft(2, '0');

    final minute = _time.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _firstDate,
      lastDate: _lastDate,
      helpText: 'Fecha de inicio',
      cancelText: 'Cancelar',
      confirmText: 'Seleccionar',
    );

    if (!mounted || selected == null) return;

    setState(() {
      _date = plannerDateOnly(selected);
    });
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Horario de la actividad',
      cancelText: 'Cancelar',
      confirmText: 'Seleccionar',
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (!mounted || selected == null) return;

    setState(() {
      _time = selected;
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) {
      return;
    }

    final task = PlannerTask(
      id: widget.task?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),

      title: _title.text.trim(),

      description: _description.text.trim(),

      category: _category,

      repeat: _repeat,

      startDate: plannerDateKey(_date),

      hour: _time.hour,

      minute: _time.minute,

      reminder: _reminder,

      completedDates: widget.task?.completedDates ?? {},
    );

    Navigator.pop(context, task);
  }

  Widget _categoryCard(PlannerCategory category) {
    final scheme = Theme.of(context).colorScheme;

    final selected = _category == category;

    final color = _categoryColor(category);

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          setState(() => _category = category);
        },
        child: AnimatedContainer(
          duration: _reduced
              ? Duration.zero
              : const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: selected ? color.withValues(alpha: 0.12) : scheme.surface,
            border: Border.all(
              color: selected ? _readable(context, color) : scheme.outline,
            ),
          ),
          child: Row(
            children: [
              Icon(
                _categoryIcon(category),
                color: _readable(context, color),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 17,
                  color: _readable(context, color),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categories() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 300 &&
                MediaQuery.textScalerOf(context).scale(16) <= 21
            ? 2
            : 1;

        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final category in PlannerCategory.values)
              SizedBox(width: width, child: _categoryCard(category)),
          ],
        );
      },
    );
  }

  Widget _scheduleTile({
    required String title,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(value),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.task == null ? 'Nueva actividad' : 'Editar actividad',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Organiza tu día.', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 10),
              const Text(
                'Planifica las actividades que sean '
                'importantes para ti.',
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _title,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la actividad',
                  hintText: 'Ej. Caminata por la tarde',
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Escribe un nombre.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLength: 180,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descripción opcional',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 20),
              Text('Categoría', style: theme.textTheme.titleLarge),
              const SizedBox(height: 14),
              _categories(),
              const SizedBox(height: 24),
              Text('Fecha y horario', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              _scheduleTile(
                title: 'Fecha de inicio',
                value: '${_formatDate(_date)} de ${_date.year}',
                icon: Icons.calendar_month_outlined,
                onTap: _pickDate,
              ),
              _scheduleTile(
                title: 'Horario',
                value: _formattedTime,
                icon: Icons.schedule_rounded,
                onTap: _pickTime,
              ),
              const SizedBox(height: 24),
              Text('Repetición', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final repeat in PlannerRepeat.values)
                    ChoiceChip(
                      label: Text(repeat.label),
                      selected: _repeat == repeat,
                      onSelected: (_) {
                        setState(() {
                          _repeat = repeat;
                        });
                      },
                    ),
                ],
              ),
              if (_repeat == PlannerRepeat.weekly) ...[
                const SizedBox(height: 12),
                Text(
                  'Se repetirá cada ${_days[_date.weekday - 1]} '
                  'desde la fecha seleccionada.',
                ),
              ],
              const SizedBox(height: 22),
              Card(
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.all(14),
                  secondary: const Icon(Icons.notifications_none_rounded),
                  title: const Text('Recordatorio interno'),
                  subtitle: const Text(
                    'Mostrar un aviso si la agenda está '
                    'abierta al llegar la hora.',
                  ),
                  value: _reminder,
                  onChanged: (value) {
                    setState(() {
                      _reminder = value;
                    });
                  },
                ),
              ),
              if (widget.task != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Los cambios de horario y repetición '
                  'se aplicarán a toda la actividad.',
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Guardar actividad'),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();

    super.dispose();
  }
}
