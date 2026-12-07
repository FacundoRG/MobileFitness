import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/app_preferences.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/studio_preferences.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/models/wellness_log.dart';
import '../../shared/widgets/tracker_screen.dart';

import '../community/community_screen.dart';
import '../nutrition/nutrition_screen.dart';
import '../notifications/reminder_service.dart';
import '../onboarding/assessment_screen.dart';
import '../onboarding/personal_information_screen.dart';
import '../planner/planner_screen.dart';
import '../pose_detection/pose_screen.dart';
import '../profile/privacy_screen.dart';
import '../profile/about_screen.dart';
import '../rewards/rewards_screen.dart';
import '../settings/personalize_screen.dart';
import '../settings/settings_screen.dart';
import '../statistics/statistics_screen.dart';
import '../steps/steps_screen.dart';
import '../wellness/wellness_center_screen.dart';
import '../workouts/workouts_screen.dart';

import 'dashboard_navigation.dart';

// ==================================================
// MODELO DE MODULOS
// ==================================================

class _Module {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const _Module(
      this.id,
      this.title,
      this.description,
      this.icon,
      this.color,
      );
}

const _modules = [
  _Module(
    'water',
    'Hidratación',
    'Tu consumo de agua',
    Icons.water_drop_rounded,
    Color(0xFF368BCD),
  ),
  _Module(
    'steps',
    'Actividad',
    'Pasos y movimiento',
    Icons.directions_walk_rounded,
    Color(0xFFC78142),
  ),
  _Module(
    'workout',
    'Ejercicios',
    'Rutinas y deportes',
    Icons.fitness_center_rounded,
    Color(0xFF7955D9),
  ),
  _Module(
    'nutrition',
    'Alimentación',
    'Comidas y recetas',
    Icons.restaurant_rounded,
    Color(0xFF328A68),
  ),
  _Module(
    'sleep',
    'Descanso',
    'Registro de sueño',
    Icons.bedtime_rounded,
    Color(0xFF7770C3),
  ),
  _Module(
    'mood',
    'Bienestar',
    'Emociones y relajación',
    Icons.spa_rounded,
    Color(0xFFB45B92),
  ),
  _Module(
    'health',
    'Mi salud',
    'Registros personales',
    Icons.monitor_heart_rounded,
    Color(0xFFC65F78),
  ),
  _Module(
    'habit',
    'Mis hábitos',
    'Organiza tu día',
    Icons.task_alt_rounded,
    Color(0xFF328F7E),
  ),
  _Module(
    'planner',
    'Mi jornada',
    'Agenda y calendario',
    Icons.calendar_month_rounded,
    Color(0xFF3980CF),
  ),
  _Module(
    'rewards',
    'Mis logros',
    'Insignias y niveles',
    Icons.emoji_events_rounded,
    Color(0xFFB98A32),
  ),
  _Module(
    'camera',
    'Cámara inteligente',
    'Análisis de movimiento',
    Icons.document_scanner_rounded,
    Color(0xFF7955D9),
  ),
  _Module(
    'community',
    'Comunidad',
    'Amigos y desafíos',
    Icons.people_alt_rounded,
    Color(0xFF6379C5),
  ),
];

// ==================================================
// DASHBOARD PRINCIPAL
// ==================================================

class DashboardScreen extends StatefulWidget {
  final UserProfile profile;
  final Map<String, dynamic> assessment;
  final VoidCallback? onProfileChanged;

  const DashboardScreen({
    super.key,
    required this.profile,
    this.assessment = const {},
    this.onProfileChanged,
  });

  @override
  State<DashboardScreen> createState() =>
      _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _preferences = AppPreferences.instance;
  final _studio = StudioPreferences.instance;
  final _service = FirestoreService();

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _search = TextEditingController();

  final _storage = SharedPreferencesAsync();

  late Stream<List<WellnessLog>> _logs;

  String _selected = 'home';

  bool _signingOut = false;
  bool _showPlanner = true;
  bool _savingPlanner = false;

  static const _plannerKey =
      'mf_dashboard_show_planner_v1';

  bool get _dark =>
      Theme.of(context).brightness == Brightness.dark;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations ||
          _preferences.reduceMotion ||
          _studio.options.reduceMotion;

  Color get _accent =>
      Theme.of(context).colorScheme.primary;

  Color get _background => _dark
      ? const Color(0xFF151827)
      : const Color(0xFFF5F4FC);

  Color get _surface => _dark
      ? const Color(0xFF24283B)
      : Colors.white;

  Color get _foreground => _dark
      ? const Color(0xFFF0EEFC)
      : const Color(0xFF23243E);

  Color get _muted => _dark
      ? const Color(0xFFB4B4CC)
      : const Color(0xFF686B83);

  @override
  void initState() {
    super.initState();
    _logs = _service.watchLogs();
    _loadPlanner();
  }

  Future<void> _loadPlanner() async {
    try {
      final value = await _storage.getBool(
        _plannerKey,
      );

      if (!mounted) return;

      setState(() {
        _showPlanner = value ?? true;
      });
    } catch (_) {
      // Conservar el valor predeterminado.
    }
  }

  Future<void> _setPlanner(bool value) async {
    if (_savingPlanner) return;

    setState(() {
      _savingPlanner = true;
    });

    try {
      await _storage.setBool(_plannerKey, value);

      if (!mounted) return;

      setState(() {
        _showPlanner = value;
      });
    } catch (_) {
      _message('No se pudo guardar la preferencia.');
    } finally {
      if (mounted) {
        setState(() {
          _savingPlanner = false;
        });
      }
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  void _select(String id) {
    if (!mounted) return;

    setState(() {
      _selected = id;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => screen,
      ),
    );
  }

  Future<void> _personalize() async {
    await Navigator.of(context).push<Object?>(
      MaterialPageRoute<Object?>(
        builder: (_) => const PersonalizeScreen(),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  // ================================================
  // ACCESO A MODULOS
  // ================================================

  Future<void> _openModule(String id) async {
    final Widget? screen = switch (id) {
      'water' => const TrackerScreen(
        kind: LogKind.water,
      ),
      'steps' => const StepsScreen(),
      'workout' => const WorkoutsScreen(),
      'nutrition' => const NutritionScreen(),
      'sleep' => const TrackerScreen(
        kind: LogKind.sleep,
      ),
      'mood' => const WellnessCenterScreen(
        kind: LogKind.mood,
      ),
      'health' => const WellnessCenterScreen(
        kind: LogKind.health,
      ),
      'habit' => const WellnessCenterScreen(
        kind: LogKind.habit,
      ),
      'planner' => const PlannerScreen(),
      'rewards' => const RewardsScreen(),
      'camera' => const PoseScreen(),
      'community' => const CommunityScreen(),
      _ => null,
    };

    if (screen != null) {
      await _open(screen);
    }
  }

  // ================================================
  // PERFIL Y EVALUACION
  // ================================================

  Future<void> _editProfile() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (pageContext) => Scaffold(
          appBar: AppBar(
            title: const Text('Editar perfil'),
          ),
          body: PersonalInformationScreen(
            profile: widget.profile,
            onCompleted: () {
              Navigator.pop(pageContext, true);
            },
          ),
        ),
      ),
    );

    if (mounted && result == true) {
      widget.onProfileChanged?.call();
    }
  }

  Future<void> _editAssessment() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (pageContext) => Scaffold(
          appBar: AppBar(
            title: const Text('Mi evaluación'),
          ),
          body: AssessmentScreen(
            initial: widget.assessment,
            onCompleted: () {
              Navigator.pop(pageContext, true);
            },
          ),
        ),
      ),
    );

    if (mounted && result == true) {
      widget.onProfileChanged?.call();
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
          'Tus registros permanecerán guardados.',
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
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    setState(() {
      _signingOut = true;
    });

    try {
      try {
        await ReminderService.instance.disableReminder();
      } catch (_) {
        _message(
          'No se pudo confirmar la cancelación '
              'de los recordatorios.',
        );
      }

      await FirebaseAuth.instance.signOut();
    } catch (_) {
      _message('No se pudo cerrar la sesión.');
    } finally {
      if (mounted) {
        setState(() {
          _signingOut = false;
        });
      }
    }
  }

  // ================================================
  // NAVEGACION
  // ================================================

  List<DashboardDestination> _destinations() {
    final order = _preferences.layout.tabs
        .map((tab) => tab.name)
        .toSet()
        .toList();

    final allIds = dashboardDestinations
        .map((item) => item.id)
        .toSet();

    if (order.length != allIds.length ||
        !order.toSet().containsAll(allIds)) {
      return dashboardDestinations;
    }

    return [
      for (final id in order)
        dashboardDestinations.firstWhere(
              (item) => item.id == id,
        ),
    ];
  }

  String _pageTitle() {
    return switch (_selected) {
      'home' => widget.profile.firstName.trim().isEmpty
          ? '¡Hola!'
          : 'Hola, ${widget.profile.firstName}',
      'explore' => 'Mis módulos',
      'progress' => 'Mi progreso',
      'community' => 'Comunidad',
      'profile' => 'Mi perfil',
      _ => 'MobileFitness',
    };
  }

  // ================================================
  // AVATAR
  // ================================================

  Widget _avatar({
    double size = 43,
  }) {
    final avatar = _studio.options.avatar;

    final color = _dark
        ? Color.lerp(
      avatar.color,
      Colors.white,
      0.45,
    )!
        : avatar.color;

    return AnimatedContainer(
      duration: _reduced
          ? Duration.zero
          : const Duration(milliseconds: 240),
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          size * 0.32,
        ),
        color: color.withValues(alpha: 0.15),
        border: Border.all(
          color: color.withValues(alpha: 0.15),
        ),
      ),
      alignment: Alignment.center,
      child: avatar == StudioAvatar.classic
          ? Text(
        widget.profile.initials,
        style: TextStyle(
          color: color,
          fontSize: size * 0.35,
          fontWeight: FontWeight.w800,
        ),
      )
          : Icon(
        avatar.icon,
        color: color,
        size: size * 0.52,
      ),
    );
  }

  // ================================================
  // MENU LATERAL
  // ================================================

  DashboardMenuItem _menuItem(
      String title,
      IconData icon,
      VoidCallback action,
      ) {
    return DashboardMenuItem(
      label: title,
      icon: icon,
      onTap: action,
    );
  }

  Widget _drawer() {
    final user = FirebaseAuth.instance.currentUser;

    return DashboardDrawer(
      name: widget.profile.fullName,
      email: user?.email ?? '',
      avatar: _avatar(size: 56),
      onSignOut: _signingOut ? null : _signOut,
      sections: [
        DashboardMenuSection(
          title: 'Mi espacio',
          items: [
            _menuItem(
              'Inicio',
              Icons.home_outlined,
                  () => _select('home'),
            ),
            _menuItem(
              'Todos los módulos',
              Icons.grid_view_rounded,
                  () => _select('explore'),
            ),
            _menuItem(
              'Mi progreso',
              Icons.bar_chart_rounded,
                  () => _select('progress'),
            ),
            _menuItem(
              'Mi jornada',
              Icons.calendar_month_outlined,
                  () => _openModule('planner'),
            ),
          ],
        ),
        DashboardMenuSection(
          title: 'Salud y actividad',
          items: [
            for (final module in _modules.where(
                  (item) => [
                'water',
                'steps',
                'workout',
                'nutrition',
                'sleep',
                'mood',
                'health',
                'habit',
                'camera',
              ].contains(item.id),
            ))
              _menuItem(
                module.title,
                module.icon,
                    () => _openModule(module.id),
              ),
          ],
        ),
        DashboardMenuSection(
          title: 'Mi mundo',
          items: [
            _menuItem(
              'Mis logros',
              Icons.emoji_events_outlined,
                  () => _openModule('rewards'),
            ),
            _menuItem(
              'Comunidad',
              Icons.people_outline_rounded,
                  () => _select('community'),
            ),
          ],
        ),
        DashboardMenuSection(
          title: 'Mi cuenta',
          items: [
            _menuItem(
              'Mi perfil',
              Icons.person_outline_rounded,
                  () => _select('profile'),
            ),
            _menuItem(
              'Personalización',
              Icons.palette_outlined,
              _personalize,
            ),
            _menuItem(
              'Recordatorios y ajustes',
              Icons.notifications_none_rounded,
                  () => _open(const SettingsScreen()),
            ),
            _menuItem(
              'Privacidad',
              Icons.shield_outlined,
                  () => _open(const PrivacyScreen()),
            ),
            _menuItem(
              'Ayuda e información',
              Icons.info_outline_rounded,
                  () => _open(const AboutScreen()),
            ),
          ],
        ),
      ],
    );
  }

  // ================================================
  // BARRA SUPERIOR
  // ================================================

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: _background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: 65,
      leading: Padding(
        padding: const EdgeInsets.only(
          left: 10,
          top: 8,
          bottom: 8,
        ),
        child: Material(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
          child: IconButton(
            tooltip: 'Abrir menú lateral',
            onPressed: () {
              _scaffoldKey.currentState?.openDrawer();
            },
            icon: Icon(
              Icons.menu_rounded,
              color: _accent,
            ),
          ),
        ),
      ),
      titleSpacing: 12,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MOBILEFITNESS',
            style: TextStyle(
              color: _muted,
              letterSpacing: 1.2,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _pageTitle(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _foreground,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Recordatorios',
          onPressed: () {
            _open(const SettingsScreen());
          },
          icon: Icon(
            Icons.notifications_none_rounded,
            color: _foreground,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 15),
          child: IconButton(
            tooltip: 'Mi perfil',
            onPressed: () => _select('profile'),
            icon: _avatar(size: 38),
          ),
        ),
      ],
    );
  }

  // ================================================
  // REGISTROS PERSONALES
  // ================================================

  String _dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  double _total(
      List<WellnessLog> logs,
      String kind,
      ) {
    final today = _dateKey(DateTime.now());

    return logs
        .where(
          (log) =>
      log.kind.name == kind &&
          log.day == today,
    )
        .fold<double>(
      0,
          (sum, log) => sum + log.value,
    );
  }

  double? _goalProgress(List<WellnessLog> logs) {
    final values = <double>[];

    final water = double.tryParse(
      '${widget.assessment['waterTarget'] ?? 0}',
    ) ?? 0;

    final steps = double.tryParse(
      '${widget.assessment['stepsTarget'] ?? 0}',
    ) ?? 0;

    if (water > 0) {
      values.add(
        (_total(logs, 'water') / water)
            .clamp(0.0, 1.0)
            .toDouble(),
      );
    }

    if (steps > 0) {
      values.add(
        (_total(logs, 'steps') / steps)
            .clamp(0.0, 1.0)
            .toDouble(),
      );
    }

    if (values.isEmpty) return null;

    return values.reduce((a, b) => a + b) /
        values.length;
  }

  // ================================================
  // BANNER PRINCIPAL
  // ================================================

  Widget _hero(
      List<WellnessLog> logs,
      bool available,
      ) {
    final progress =
    available ? _goalProgress(logs) : null;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(
              _accent,
              const Color(0xFF28244D),
              0.35,
            )!,
            const Color(0xFF4947A4),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: _accent.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          if (_preferences.layout.showArt)
            const Positioned.fill(
              child: CustomPaint(
                painter: _LandscapePainter(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Text(
                  'TU BIENESTAR DIARIO',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Un nuevo día para avanzar.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (progress != null) ...[
                      const SizedBox(width: 12),
                      _progressRing(progress),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Organiza tu jornada a tu ritmo.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor:
                    const Color(0xFF5141AE),
                  ),
                  onPressed: () {
                    _openModule('planner');
                  },
                  icon: const Icon(
                    Icons.calendar_today_rounded,
                    size: 16,
                  ),
                  label: const Text('Mi jornada'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressRing(double progress) {
    return Semantics(
      label: 'Progreso medio de las metas configuradas '
          'de agua y pasos',
      value: '${(progress * 100).round()} por ciento',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 70,
            height: 70,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: 0,
                    end: progress,
                  ),
                  duration: _reduced
                      ? Duration.zero
                      : const Duration(
                    milliseconds: 600,
                  ),
                  builder: (context, value, child) {
                    return SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: value,
                        strokeWidth: 5,
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                    );
                  },
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Mis metas',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // INDICADORES COMPACTOS
  // ================================================

  Widget _metric({
    required String title,
    required String value,
    required String unit,
    required String module,
    required IconData icon,
    required Color color,
  }) {
    final iconColor = _dark
        ? Color.lerp(color, Colors.white, 0.45)!
        : color;

    return Material(
      color: _surface,
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openModule(module),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 12,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Container(
                width: 29,
                height: 29,
                decoration: BoxDecoration(
                  color: iconColor.withValues(
                    alpha: 0.12,
                  ),
                  borderRadius:
                  BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 18,
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    color: _foreground,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                unit,
                style: TextStyle(
                  color: _muted,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                style: TextStyle(
                  color: _foreground,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary(
      List<WellnessLog> logs,
      bool available,
      ) {
    String value(
        String kind, {
          int digits = 0,
        }) {
      if (!available) return '—';

      return _total(logs, kind)
          .toStringAsFixed(digits);
    }

    final cards = [
      _metric(
        title: 'Pasos',
        value: value('steps'),
        unit: 'pasos',
        module: 'steps',
        icon: Icons.directions_walk_rounded,
        color: const Color(0xFFC78142),
      ),
      _metric(
        title: 'Agua',
        value: value('water'),
        unit: 'ml',
        module: 'water',
        icon: Icons.water_drop_rounded,
        color: const Color(0xFF368BCD),
      ),
      _metric(
        title: 'Ejercicio',
        value: value('workout'),
        unit: 'min',
        module: 'workout',
        icon: Icons.fitness_center_rounded,
        color: const Color(0xFF7955D9),
      ),
      _metric(
        title: 'Sueño',
        value: value('sleep', digits: 1),
        unit: 'horas',
        module: 'sleep',
        icon: Icons.bedtime_rounded,
        color: const Color(0xFF7770C3),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale =
        MediaQuery.textScalerOf(context).scale(16);

        final columns =
        constraints.maxWidth >= 320 &&
            textScale <= 19
            ? 4
            : 2;

        final width =
            (constraints.maxWidth -
                (columns - 1) * 8) /
                columns;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final card in cards)
              SizedBox(
                width: width,
                child: card,
              ),
          ],
        );
      },
    );
  }

  // ================================================
  // TARJETAS DE MODULOS
  // ================================================

  Widget _moduleCard(_Module module) {
    final color = _dark
        ? Color.lerp(
      module.color,
      Colors.white,
      0.45,
    )!
        : module.color;

    return Material(
      color: Color.lerp(
        _surface,
        module.color,
        _dark ? 0.12 : 0.10,
      ),
      borderRadius: BorderRadius.circular(21),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openModule(module.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 41,
                    height: 41,
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius:
                      BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: module.color.withValues(
                            alpha: 0.10,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      module.icon,
                      color: color,
                      size: 24,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.north_east_rounded,
                    size: 15,
                    color: color,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                module.title,
                style: TextStyle(
                  color: _foreground,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                module.description,
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _moduleGrid(
      List<_Module> modules, {
        bool forceGrid = false,
      }) {
    if (modules.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: Text(
          'No hay módulos para mostrar.',
          style: TextStyle(color: _muted),
          textAlign: TextAlign.center,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText =
            MediaQuery.textScalerOf(context)
                .scale(16) > 22;

        final columns = largeText ||
            constraints.maxWidth < 280 ||
            (!forceGrid &&
                !_preferences.layout.compact)
            ? 1
            : constraints.maxWidth >= 700
            ? 3
            : 2;

        final width =
            (constraints.maxWidth -
                (columns - 1) * 10) /
                columns;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final module in modules)
              SizedBox(
                width: width,
                child: _moduleCard(module),
              ),
          ],
        );
      },
    );
  }

  List<_Module> _homeModules() {
    final ids = <String>[];

    for (
    final panel
    in _preferences.layout.visiblePanels
    ) {
      final id = switch (panel.name) {
        'protein' => 'nutrition',
        'habits' => 'habit',
        'streak' => 'rewards',
        _ => panel.name,
      };

      if (!ids.contains(id)) {
        ids.add(id);
      }
    }

    if (_showPlanner && !ids.contains('planner')) {
      ids.add('planner');
    }

    return [
      for (final id in ids)
        for (final module in _modules)
          if (module.id == id) module,
    ];
  }

  // ================================================
  // ACTIVIDAD SEMANAL
  // ================================================

  Widget _weekly(List<WellnessLog> logs) {
    final now = DateTime.now();

    final days = List.generate(
      7,
          (index) => DateTime(
        now.year,
        now.month,
        now.day - 6 + index,
      ),
    );

    final dates = logs
        .map((log) => log.day)
        .toSet();

    const labels = [
      'L', 'M', 'X', 'J', 'V', 'S', 'D',
    ];

    final count = days
        .where(
          (day) => dates.contains(_dateKey(day)),
    )
        .length;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Text(
            '$count de 7 días con registros',
            style: TextStyle(
              color: _foreground,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final day in days)
                Expanded(
                  child: Padding(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 3,
                    ),
                    child: Column(
                      children: [
                        Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: dates.contains(
                              _dateKey(day),
                            )
                                ? _accent
                                : _accent.withValues(
                              alpha: 0.10,
                            ),
                            borderRadius:
                            BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              dates.contains(
                                _dateKey(day),
                              )
                                  ? Icons.check_rounded
                                  : Icons.remove_rounded,
                              size: 17,
                              color: dates.contains(
                                _dateKey(day),
                              )
                                  ? Theme.of(context)
                                  .colorScheme
                                  .onPrimary
                                  : _accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          labels[day.weekday - 1],
                          style: TextStyle(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ================================================
  // TITULOS
  // ================================================

  Widget _section(
      String title, {
        String? action,
        VoidCallback? onTap,
      }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: _foreground,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onTap,
            child: Text(
              action,
              style: TextStyle(
                color: _accent,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }

  // ================================================
  // INICIO
  // ================================================

  Widget _home(
      AsyncSnapshot<List<WellnessLog>> snapshot,
      ) {
    final logs =
        snapshot.data ?? <WellnessLog>[];

    final available =
        snapshot.hasData && !snapshot.hasError;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        16, 10, 16, 22,
      ),
      children: [
        _hero(logs, available),
        const SizedBox(height: 18),

        _section('Mi resumen de hoy'),
        const SizedBox(height: 10),

        if (snapshot.hasError)
          Card(
            child: ListTile(
              title: const Text(
                'No se pudieron cargar tus registros.',
              ),
              trailing: IconButton(
                tooltip: 'Reintentar',
                icon: const Icon(
                  Icons.refresh_rounded,
                ),
                onPressed: () {
                  setState(() {
                    _logs = _service.watchLogs();
                  });
                },
              ),
            ),
          )
        else if (!snapshot.hasData)
          const LinearProgressIndicator(),

        _summary(logs, available),
        const SizedBox(height: 18),

        _section(
          'Mis paneles',
          action: 'Personalizar',
          onTap: _personalize,
        ),

        _moduleGrid(_homeModules()),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: () => _select('explore'),
          icon: const Icon(Icons.grid_view_rounded),
          label: const Text('Ver todos los módulos'),
        ),

        const SizedBox(height: 20),

        _section(
          'Actividad semanal',
          action: 'Ver progreso',
          onTap: () => _select('progress'),
        ),

        const SizedBox(height: 8),

        if (available)
          _weekly(logs)
        else
          Text(
            'Resumen no disponible.',
            style: TextStyle(color: _muted),
          ),

        const SizedBox(height: 16),

        Card(
          color: _surface,
          child: SwitchListTile(
            secondary: Icon(
              Icons.calendar_month_outlined,
              color: _accent,
            ),
            title: const Text(
              'Mostrar Mi jornada',
            ),
            subtitle: const Text(
              'Añadir la agenda a mis paneles.',
            ),
            value: _showPlanner,
            onChanged: _savingPlanner
                ? null
                : _setPlanner,
          ),
        ),
      ],
    );
  }

  // ================================================
  // DIRECTORIO DE MODULOS
  // ================================================

  Widget _explore() {
    final query =
    _search.text.trim().toLowerCase();

    final results = _modules.where((module) {
      return module.title
          .toLowerCase()
          .contains(query) ||
          module.description
              .toLowerCase()
              .contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Explora tu bienestar',
          style: TextStyle(
            color: _foreground,
            fontSize: 27,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          'Todas tus herramientas en un solo lugar.',
          style: TextStyle(color: _muted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            filled: true,
            fillColor: _surface,
            hintText: 'Buscar un módulo...',
            prefixIcon: const Icon(
              Icons.search_rounded,
            ),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
              tooltip: 'Limpiar búsqueda',
              onPressed: () {
                _search.clear();
                setState(() {});
              },
              icon: const Icon(
                Icons.close_rounded,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _section('${results.length} módulos'),
        const SizedBox(height: 12),
        _moduleGrid(
          results,
          forceGrid: true,
        ),
      ],
    );
  }

  // ================================================
  // PERFIL
  // ================================================

  Widget _profileTile(
      String title,
      String subtitle,
      IconData icon,
      VoidCallback action,
      ) {
    return Card(
      color: _surface,
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        contentPadding: const EdgeInsets.all(13),
        leading: Icon(icon, color: _accent),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(
          Icons.chevron_right_rounded,
        ),
        onTap: action,
      ),
    );
  }

  Widget _profile() {
    final user = FirebaseAuth.instance.currentUser;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(23),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Column(
            children: [
              GestureDetector(
                onTap: _personalize,
                child: _avatar(size: 87),
              ),
              const SizedBox(height: 14),
              Text(
                widget.profile.fullName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _foreground,
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                user?.email ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 12),
              Chip(
                avatar: Icon(
                  user?.emailVerified == true
                      ? Icons.verified_outlined
                      : Icons.info_outline_rounded,
                  color: _accent,
                  size: 17,
                ),
                label: Text(
                  user?.emailVerified == true
                      ? 'Correo verificado'
                      : 'Correo pendiente',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        _section('Mi cuenta'),
        const SizedBox(height: 10),

        _profileTile(
          'Información personal',
          'Editar mi perfil',
          Icons.badge_outlined,
          _editProfile,
        ),
        _profileTile(
          'Mi evaluación',
          'Objetivos y preferencias',
          Icons.assignment_outlined,
          _editAssessment,
        ),
        _profileTile(
          'MobileFitness Studio',
          'Avatar, temas y accesibilidad',
          Icons.palette_outlined,
          _personalize,
        ),
        _profileTile(
          'Configuración',
          'Preferencias y recordatorios',
          Icons.settings_outlined,
              () => _open(const SettingsScreen()),
        ),

        const SizedBox(height: 16),

        _section('Privacidad y ayuda'),
        const SizedBox(height: 10),

        _profileTile(
          'Mis datos y privacidad',
          'Administrar mi información',
          Icons.shield_outlined,
              () => _open(const PrivacyScreen()),
        ),
        _profileTile(
          'Acerca de MobileFitness',
          'Información del proyecto',
          Icons.info_outline_rounded,
              () => _open(const AboutScreen()),
        ),

        const SizedBox(height: 18),

        OutlinedButton.icon(
          onPressed: _signingOut
              ? null
              : _signOut,
          icon: const Icon(Icons.logout_rounded),
          label: Text(
            _signingOut
                ? 'Cerrando sesión...'
                : 'Cerrar sesión',
          ),
        ),
      ],
    );
  }

  // ================================================
  // CONTENIDO ACTIVO
  // ================================================

  Widget _content(
      AsyncSnapshot<List<WellnessLog>> snapshot,
      ) {
    switch (_selected) {
      case 'explore':
        return _explore();

      case 'progress':
        if (snapshot.hasError) {
          return Center(
            child: FilledButton.icon(
              onPressed: () {
                setState(() {
                  _logs = _service.watchLogs();
                });
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text(
                'Reintentar cargar estadísticas',
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        return StatisticsScreen(
          logs: snapshot.data!,
        );

      case 'community':
        return const CommunityScreen();

      case 'profile':
        return _profile();

      default:
        return _home(snapshot);
    }
  }

  // ================================================
  // ESTRUCTURA PRINCIPAL
  // ================================================

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _preferences,
        _studio,
      ]),
      builder: (context, child) {
        return StreamBuilder<List<WellnessLog>>(
          stream: _logs,
          builder: (context, snapshot) {
            return Scaffold(
              key: _scaffoldKey,
              backgroundColor: _background,
              appBar: _appBar(),
              drawer: _drawer(),
              body: SafeArea(
                top: false,
                bottom: false,
                child: KeyedSubtree(
                  key: ValueKey(_selected),
                  child: _content(snapshot),
                ),
              ),
              bottomNavigationBar:
              DashboardNavigationBar(
                destinations: _destinations(),
                selected: _selected,
                reduceMotion: _reduced,
                onChanged: _select,
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }
}

// ==================================================
// ILUSTRACION DEL BANNER
// ==================================================

class _LandscapePainter extends CustomPainter {
  const _LandscapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final w = size.width;
    final h = size.height;

    canvas.drawCircle(
      Offset(w * 0.82, h * 0.22),
      w * 0.09,
      Paint()
        ..color = const Color(0xFFFFDFAE)
            .withValues(alpha: 0.25),
    );

    final mountain = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.85)
      ..lineTo(w * 0.21, h * 0.50)
      ..lineTo(w * 0.36, h * 0.76)
      ..lineTo(w * 0.62, h * 0.30)
      ..lineTo(w * 0.81, h * 0.73)
      ..lineTo(w, h * 0.46)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      mountain,
      Paint()
        ..color = const Color(0xFFDED3FF)
            .withValues(alpha: 0.18),
    );

    final ground = Path()
      ..moveTo(0, h * 0.92)
      ..quadraticBezierTo(
        w * 0.22,
        h * 0.70,
        w * 0.51,
        h * 0.89,
      )
      ..quadraticBezierTo(
        w * 0.75,
        h * 0.64,
        w,
        h * 0.81,
      )
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      ground,
      Paint()
        ..color = Colors.white.withValues(
          alpha: 0.12,
        ),
    );
  }

  @override
  bool shouldRepaint(
      covariant _LandscapePainter oldDelegate,
      ) {
    return false;
  }
}