import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'nutrition_models.dart';
import 'nutrition_storage.dart';

import 'nutrition_legacy_screen.dart' as legacy;

export 'nutrition_legacy_screen.dart' hide NutritionScreen;

// ==================================================
// NUTRITION PRO
// ==================================================

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() =>
      _NutritionScreenState();
}

class _NutritionScreenState
    extends State<NutritionScreen> {
  static const _green = Color(0xFF328A68);

  static const _days = [
    'Lun', 'Mar', 'Mié', 'Jue',
    'Vie', 'Sáb', 'Dom',
  ];

  static const _months = [
    'enero', 'febrero', 'marzo',
    'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre',
    'octubre', 'noviembre', 'diciembre',
  ];

  final _auth = FirebaseAuth.instance;

  final _search = TextEditingController();

  late final String? _uid;

  NutritionStorage? _storage;

  StreamSubscription<User?>? _subscription;

  NutritionPlan _plan = const NutritionPlan();

  late DateTime _week;

  int _selectedDay = 0;

  bool _loading = true;
  bool _saving = false;
  bool _loadError = false;
  bool _invalidSession = false;
  bool _favoritesOnly = false;

  bool get _authorized =>
      !_invalidSession &&
          _uid != null &&
          _auth.currentUser?.uid == _uid &&
          _auth.currentUser?.emailVerified == true;

  bool get _dark =>
      Theme.of(context).brightness ==
          Brightness.dark;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations;

  Color get _accent => _dark
      ? const Color(0xFF80D5AD)
      : _green;

  Color get _surface =>
      Theme.of(context).colorScheme.surface;

  Color get _foreground =>
      Theme.of(context).colorScheme.onSurface;

  Color get _muted =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  DateTime get _date => nutritionAddDays(
    _week,
    _selectedDay,
  );

  // ================================================
  // INICIALIZACION
  // ================================================

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _uid = _auth.currentUser?.uid;

    _week = nutritionWeekStart(now);

    _selectedDay = now.weekday - 1;

    if (_uid != null) {
      _storage = NutritionStorage(
        uid: _uid,
      );
    }

    _subscription = _auth.authStateChanges().listen(
          (user) {
        if (!mounted) return;

        if (user?.uid != _uid ||
            user?.emailVerified != true) {
          setState(() {
            _invalidSession = true;
            _plan = const NutritionPlan();
          });
        }
      },
    );

    unawaited(_load());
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
      _loadError = false;
    });

    try {
      final plan = await _storage!.load();

      if (!mounted || !_authorized) return;

      setState(() {
        _plan = plan;
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() {
          _loadError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<bool> _save(
      NutritionPlan plan,
      ) async {
    if (!_authorized ||
        _saving ||
        _loading ||
        _loadError ||
        _storage == null) {
      return false;
    }

    setState(() {
      _saving = true;
    });

    try {
      await _storage!.save(plan);

      if (!mounted || !_authorized) {
        return false;
      }

      setState(() {
        _plan = plan;
      });

      return true;
    } catch (_) {
      _message(
        'No se pudieron guardar los cambios.',
      );

      return false;
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // ================================================
  // SEMANAS
  // ================================================

  void _changeWeek(int direction) {
    if (_saving) return;

    setState(() {
      _week = nutritionAddDays(
        _week,
        direction * 7,
      );
    });
  }

  void _goToday() {
    final now = DateTime.now();

    setState(() {
      _week = nutritionWeekStart(now);

      _selectedDay = now.weekday - 1;
    });
  }

  String _weekLabel() {
    final end = nutritionAddDays(_week, 6);

    if (_week.month == end.month &&
        _week.year == end.year) {
      return '${_week.day} – ${end.day} de '
          '${_months[end.month - 1]}, ${end.year}';
    }

    return '${_week.day} ${_months[_week.month - 1]} '
        '${_week.year} – '
        '${end.day} ${_months[end.month - 1]} '
        '${end.year}';
  }

  String _dayLabel(DateTime date) {
    return '${_days[date.weekday - 1]}, '
        '${date.day} de ${_months[date.month - 1]}';
  }

  // ================================================
  // ICONOS DE COMIDAS
  // ================================================

  IconData _mealIcon(MealSlot slot) {
    return switch (slot) {
      MealSlot.breakfast =>
      Icons.wb_twilight_rounded,
      MealSlot.lunch =>
      Icons.restaurant_rounded,
      MealSlot.snack =>
      Icons.apple_rounded,
      MealSlot.dinner =>
      Icons.bedtime_outlined,
    };
  }

  Color _mealColor(MealSlot slot) {
    return switch (slot) {
      MealSlot.breakfast =>
      const Color(0xFFC38B3A),
      MealSlot.lunch =>
      const Color(0xFF328A68),
      MealSlot.snack =>
      const Color(0xFFCA795F),
      MealSlot.dinner =>
      const Color(0xFF8071BC),
    };
  }

  Color _readable(Color color) {
    return _dark
        ? Color.lerp(
      color,
      Colors.white,
      0.45,
    )!
        : color;
  }

  // ================================================
  // REGISTROS NUTRICIONALES EXISTENTES
  // ================================================

  Future<void> _openLegacy() async {
    if (!_authorized) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
        const legacy.NutritionScreen(),
      ),
    );
  }

  // ================================================
  // SELECCIONAR RECETA
  // ================================================

  Future<void> _chooseMeal(
      MealSlot slot,
      ) async {
    if (_saving || !_authorized) return;

    final date = _date;

    if (_plan.recipes.isEmpty) {
      _message(
        'Primero crea una receta en la biblioteca.',
      );

      return;
    }

    final result = await showDialog<String>(
      context: context,
      builder: (_) => _RecipePickerDialog(
        plan: _plan,
        title: slot.label,
      ),
    );

    if (!mounted ||
        !_authorized ||
        result == null) {
      return;
    }

    final saved = await _save(
      _plan.setMeal(date, slot, result),
    );

    if (saved) {
      _message(
        '${slot.label} añadido a tu planificación.',
      );
    }
  }

  Future<void> _removeMeal(
      MealSlot slot,
      ) async {
    if (_saving || !_authorized) return;

    final saved = await _save(
      _plan.setMeal(
        _date,
        slot,
        null,
      ),
    );

    if (saved) {
      _message(
        'Comida retirada de la planificación.',
      );
    }
  }

  // ================================================
  // CREAR Y EDITAR RECETAS
  // ================================================

  String _newRecipeId() {
    var number =
        DateTime.now().microsecondsSinceEpoch;

    while (
    _plan.recipeById('recipe_$number') != null
    ) {
      number++;
    }

    return 'recipe_$number';
  }

  Future<void> _editRecipe({
    MealRecipe? recipe,
  }) async {
    if (_saving || !_authorized) return;

    final result = await showDialog<MealRecipe>(
      context: context,
      builder: (_) => _RecipeEditorDialog(
        recipe: recipe,
        id: recipe?.id ?? _newRecipeId(),
      ),
    );

    if (!mounted ||
        !_authorized ||
        result == null) {
      return;
    }

    try {
      final updated = _plan.saveRecipe(result);

      final saved = await _save(updated);

      if (saved) {
        _message(
          recipe == null
              ? 'Receta creada correctamente.'
              : 'Receta actualizada.',
        );
      }
    } catch (_) {
      _message(
        'Comprueba los datos de la receta.',
      );
    }
  }

  Future<void> _favorite(
      MealRecipe recipe,
      ) async {
    if (_saving || !_authorized) return;

    await _save(
      _plan.toggleFavorite(recipe.id),
    );
  }

  Future<void> _deleteRecipe(
      MealRecipe recipe,
      ) async {
    if (_saving || !_authorized) return;

    if (_plan.isRecipeUsed(recipe.id)) {
      _message(
        'Retira primero esta receta de las '
            'comidas donde está planificada.',
      );

      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar receta'),
        content: Text(
          '¿Quieres eliminar "${recipe.name}"? '
              'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true) {
      return;
    }

    final saved = await _save(
      _plan.removeRecipe(recipe.id),
    );

    if (saved) {
      _message('Receta eliminada.');
    }
  }

  // ================================================
  // CONSULTAR RECETA
  // ================================================

  Future<void> _showRecipe(
      MealRecipe recipe,
      ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SizedBox(
          height:
          MediaQuery.sizeOf(sheetContext).height *
              0.72,
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Icon(
                Icons.restaurant_rounded,
                color: _accent,
                size: 45,
              ),
              const SizedBox(height: 18),
              Text(
                recipe.name,
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext)
                    .textTheme
                    .headlineSmall,
              ),
              const SizedBox(height: 24),
              Text(
                'Ingredientes',
                style: Theme.of(sheetContext)
                    .textTheme
                    .titleLarge,
              ),
              const SizedBox(height: 10),
              for (final ingredient
              in recipe.ingredients)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.check_circle_outline_rounded,
                    color: _accent,
                    size: 20,
                  ),
                  title: Text(ingredient),
                ),
              if (recipe.instructions.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Preparación',
                  style: Theme.of(sheetContext)
                      .textTheme
                      .titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  recipe.instructions,
                  style: const TextStyle(
                    height: 1.6,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const Text(
                'Adapta los ingredientes a tus '
                    'preferencias, alergias y necesidades.',
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () =>
                    Navigator.pop(sheetContext),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        );
      },
    );
  }

  // ================================================
  // ENCABEZADO VISUAL
  // ================================================

  Widget _hero() {
    final planned = _plan.weeklyCount(_week);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF367C60),
            Color(0xFF24533F),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: _green.withValues(
              alpha: 0.15,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            const Text(
              'NUTRITION PRO',
              style: TextStyle(
                color: Color(0xFFE0F3E7),
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Organiza tus comidas.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 9),
                      Text(
                        'Tu semana, tus recetas, '
                            'tus preferencias.',
                        style: TextStyle(
                          color: Color(0xFFE0F3E7),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const SizedBox(
                  width: 83,
                  height: 83,
                  child: CustomPaint(
                    painter: _FoodArtwork(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              '$planned de 28 espacios planificados',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius:
              BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: planned / 28,
                minHeight: 6,
                color: const Color(0xFFACEDCA),
                backgroundColor: Colors.white24,
              ),
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(
                  Icons.save_outlined,
                  color: Colors.white,
                  size: 15,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Disponible sin conexión',
                    style: TextStyle(
                      color: Color(0xFFE0F3E7),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // SELECTOR DE SEMANA
  // ================================================

  Widget _weekSelector({
    bool showDays = true,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => _changeWeek(-1),
                icon: const Icon(
                  Icons.chevron_left_rounded,
                ),
              ),
              Expanded(
                child: Text(
                  _weekLabel(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _foreground,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Semana siguiente',
                onPressed: () => _changeWeek(1),
                icon: const Icon(
                  Icons.chevron_right_rounded,
                ),
              ),
            ],
          ),

          if (showDays) ...[
            const SizedBox(height: 8),

            LayoutBuilder(
              builder: (context, constraints) {
                final largeText =
                    MediaQuery.textScalerOf(context)
                        .scale(14) > 19;

                if (largeText ||
                    constraints.maxWidth < 280) {
                  return Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (var i = 0; i < 7; i++)
                        SizedBox(
                          width: 64,
                          child: _dayButton(i),
                        ),
                    ],
                  );
                }

                return Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Padding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 2,
                          ),
                          child: _dayButton(i),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],

          const SizedBox(height: 6),

          TextButton.icon(
            onPressed: _goToday,
            icon: Icon(
              Icons.today_rounded,
              color: _accent,
              size: 17,
            ),
            label: Text(
              'Volver a hoy',
              style: TextStyle(color: _accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayButton(int index) {
    final date = nutritionAddDays(
      _week,
      index,
    );

    final selected = index == _selectedDay;

    final count = _plan.plannedCount(date);

    return Semantics(
      selected: selected,
      button: true,
      label:
      '${_dayLabel(date)}, $count comidas planificadas',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () {
            setState(() {
              _selectedDay = index;
            });
          },
          child: AnimatedContainer(
            duration: _reduced
                ? Duration.zero
                : const Duration(
              milliseconds: 220,
            ),
            padding: const EdgeInsets.symmetric(
              vertical: 11,
              horizontal: 2,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF28694F)
                  : _accent.withValues(
                alpha: 0.07,
              ),
              borderRadius:
              BorderRadius.circular(13),
            ),
            child: Column(
              children: [
                Text(
                  _days[index],
                  style: TextStyle(
                    color: selected
                        ? Colors.white70
                        : _muted,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : _foreground,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: count == 0
                        ? Colors.transparent
                        : selected
                        ? Colors.white
                        : _accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================================================
  // TARJETAS DE COMIDAS
  // ================================================

  Widget _mealCard(MealSlot slot) {
    final recipe = _plan.mealAt(
      _date,
      slot,
    );

    final color = _readable(
      _mealColor(slot),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius:
                    BorderRadius.circular(15),
                    color: color.withValues(
                      alpha: 0.13,
                    ),
                  ),
                  child: Icon(
                    _mealIcon(slot),
                    color: color,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot.label,
                        style: TextStyle(
                          color: _foreground,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        recipe?.name ??
                            'Sin planificar',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: recipe == null
                      ? 'Añadir comida'
                      : 'Cambiar comida',
                  onPressed: () =>
                      _chooseMeal(slot),
                  icon: Icon(
                    recipe == null
                        ? Icons.add_circle_outline
                        : Icons.edit_outlined,
                    color: _accent,
                  ),
                ),
              ],
            ),

            if (recipe != null) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        _showRecipe(recipe),
                    icon: const Icon(
                      Icons.menu_book_outlined,
                      size: 17,
                    ),
                    label: const Text('Ver receta'),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        _removeMeal(slot),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: Theme.of(context)
                          .colorScheme
                          .error,
                    ),
                    label: const Text('Retirar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ================================================
  // PESTANA MI PLAN
  // ================================================

  Widget _plannerTab() {
    return ListView(
      key: const PageStorageKey('nutrition_plan'),
      padding: const EdgeInsets.all(16),
      children: [
        _hero(),

        const SizedBox(height: 22),

        Text(
          'Mi plan semanal',
          style:
          Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 12),

        _weekSelector(),

        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: Text(
                _dayLabel(_date),
                style: TextStyle(
                  color: _foreground,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${_plan.plannedCount(_date)}/4',
              style: TextStyle(
                color: _accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        for (final slot in MealSlot.values)
          _mealCard(slot),

        const SizedBox(height: 10),

        OutlinedButton.icon(
          onPressed: _openLegacy,
          icon: const Icon(
            Icons.monitor_heart_outlined,
          ),
          label: const Text(
            'Mis registros nutricionales',
          ),
        ),

        const SizedBox(height: 16),

        Text(
          'La planificación es opcional y no '
              'representa una evaluación de tu salud.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 11,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ================================================
  // TARJETAS DE RECETAS
  // ================================================

  Widget _recipeCard(MealRecipe recipe) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 49,
                  height: 49,
                  decoration: BoxDecoration(
                    color: _accent.withValues(
                      alpha: 0.12,
                    ),
                    borderRadius:
                    BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.restaurant_menu_rounded,
                    color: _accent,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.name,
                        style: TextStyle(
                          color: _foreground,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${recipe.ingredients.length} ingredientes',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: recipe.favorite
                      ? 'Quitar de favoritas'
                      : 'Añadir a favoritas',
                  onPressed: () =>
                      _favorite(recipe),
                  icon: Icon(
                    recipe.favorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: recipe.favorite
                        ? const Color(0xFFE16C88)
                        : _muted,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final ingredient
                in recipe.ingredients.take(4))
                  Chip(
                    label: Text(ingredient),
                    visualDensity:
                    VisualDensity.compact,
                  ),
                if (recipe.ingredients.length > 4)
                  Chip(
                    label: Text(
                      '+${recipe.ingredients.length - 4}',
                    ),
                    visualDensity:
                    VisualDensity.compact,
                  ),
              ],
            ),

            const SizedBox(height: 10),

            Wrap(
              spacing: 5,
              children: [
                TextButton(
                  onPressed: () =>
                      _showRecipe(recipe),
                  child: const Text('Ver receta'),
                ),
                TextButton.icon(
                  onPressed: () => _editRecipe(
                    recipe: recipe,
                  ),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 17,
                  ),
                  label: const Text('Editar'),
                ),
                IconButton(
                  tooltip: 'Eliminar receta',
                  onPressed: () =>
                      _deleteRecipe(recipe),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context)
                        .colorScheme
                        .error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // PESTANA RECETAS
  // ================================================

  Widget _recipesTab() {
    final recipes = _plan.searchRecipes(
      _search.text,
      onlyFavorites: _favoritesOnly,
    );

    return ListView(
      key: const PageStorageKey('nutrition_recipes'),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Mi biblioteca',
          style:
          Theme.of(context).textTheme.headlineSmall,
        ),

        const SizedBox(height: 7),

        Text(
          'Guarda y organiza tus recetas favoritas.',
          style: TextStyle(color: _muted),
        ),

        const SizedBox(height: 18),

        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor:
            const Color(0xFF28694F),
            foregroundColor: Colors.white,
          ),
          onPressed: () => _editRecipe(),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Crear nueva receta'),
        ),

        const SizedBox(height: 15),

        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Nombre o ingredientes...',
            prefixIcon: const Icon(
              Icons.search_rounded,
            ),
            suffixIcon: IconButton(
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

        const SizedBox(height: 12),

        Wrap(
          spacing: 9,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: !_favoritesOnly,
              onSelected: (_) {
                setState(() {
                  _favoritesOnly = false;
                });
              },
            ),
            ChoiceChip(
              avatar: const Icon(
                Icons.favorite_border_rounded,
                size: 17,
              ),
              label: const Text('Favoritas'),
              selected: _favoritesOnly,
              onSelected: (_) {
                setState(() {
                  _favoritesOnly = true;
                });
              },
            ),
          ],
        ),

        const SizedBox(height: 14),

        Text(
          '${recipes.length} recetas',
          style: TextStyle(
            color: _muted,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 10),

        if (recipes.isEmpty)
          _empty(
            Icons.menu_book_outlined,
            'No encontramos recetas',
            'Crea una receta o cambia la búsqueda.',
          ),

        for (final recipe in recipes)
          _recipeCard(recipe),
      ],
    );
  }

  // ================================================
  // LISTA DE COMPRAS
  // ================================================

  Widget _shoppingTab() {
    final items = _plan.shoppingForWeek(_week);

    final completed = items.where(
          (item) => item.purchased,
    ).length;

    final ordered = [...items];

    ordered.sort((a, b) {
      final statusA = a.purchased ? 1 : 0;
      final statusB = b.purchased ? 1 : 0;

      final comparison =
      statusA.compareTo(statusB);

      if (comparison != 0) {
        return comparison;
      }

      return a.key.compareTo(b.key);
    });

    return ListView(
      key: const PageStorageKey('nutrition_shopping'),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Mi lista de compras',
          style:
          Theme.of(context).textTheme.headlineSmall,
        ),

        const SizedBox(height: 8),

        Text(
          'Los ingredientes se generan desde '
              'las comidas de tu semana.',
          style: TextStyle(color: _muted),
        ),

        const SizedBox(height: 18),

        _weekSelector(
          showDays: false,
        ),

        const SizedBox(height: 18),

        Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            color: _accent.withValues(
              alpha: 0.10,
            ),
            borderRadius:
            BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.shopping_basket_outlined,
                    color: _accent,
                    size: 32,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      '$completed de ${items.length} ingredientes',
                      style: TextStyle(
                        color: _foreground,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              ClipRRect(
                borderRadius:
                BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: items.isEmpty
                      ? 0
                      : completed / items.length,
                  minHeight: 8,
                  color: _accent,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 15),

        if (items.isEmpty)
          _empty(
            Icons.shopping_cart_outlined,
            'Tu lista está vacía',
            'Añade comidas a esta semana para '
                'generar los ingredientes.',
          ),

        for (final item in ordered)
          Card(
            margin: const EdgeInsets.only(
              bottom: 8,
            ),
            child: CheckboxListTile(
              value: item.purchased,
              activeColor:
              const Color(0xFF328A68),
              onChanged: _saving
                  ? null
                  : (value) {
                if (value == null) return;

                _save(
                  _plan.setPurchased(
                    _week,
                    item.key,
                    value,
                  ),
                );
              },
              controlAffinity:
              ListTileControlAffinity.leading,
              title: Text(
                item.name,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: item.purchased
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
              subtitle: Text(
                'Utilizado en '
                    '${item.occurrences} '
                    '${item.occurrences == 1 ? 'comida' : 'comidas'}',
              ),
            ),
          ),

        if (completed > 0) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () {
              _save(
                _plan.resetShopping(_week),
              );
            },
            icon: const Icon(
              Icons.restart_alt_rounded,
            ),
            label: const Text(
              'Desmarcar todos los ingredientes',
            ),
          ),
        ],

        const SizedBox(height: 18),

        Text(
          'Revisa las cantidades antes de comprar. '
              'Si modificas las comidas de esta semana, '
              'se reiniciarán sus casillas de compra.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ================================================
  // ESTADOS VACIOS
  // ================================================

  Widget _empty(
      IconData icon,
      String title,
      String description,
      ) {
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 47,
            color: _accent,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _foreground,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _muted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // INTERFAZ PRINCIPAL
  // ================================================

  Widget _content() {
    if (!_authorized) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _empty(
            Icons.lock_outline_rounded,
            'Sesión no disponible',
            'Debes utilizar una cuenta verificada.',
          ),
        ),
      );
    }

    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: _accent,
        ),
      );
    }

    if (_loadError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _empty(
                Icons.error_outline_rounded,
                'No se pudieron cargar tus datos',
                'Tus datos existentes no se '
                    'sobrescribirán.',
              ),
              const SizedBox(height: 15),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(
                  Icons.refresh_rounded,
                ),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_saving)
          LinearProgressIndicator(
            color: _accent,
            minHeight: 3,
          ),

        Expanded(
          child: AbsorbPointer(
            absorbing: _saving,
            child: TabBarView(
              children: [
                _plannerTab(),
                _recipesTab(),
                _shoppingTab(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: _dark
            ? const Color(0xFF151E20)
            : const Color(0xFFF2F6F3),
        appBar: AppBar(
          title: const Text(
            'Mi alimentación',
          ),
          actions: [
            IconButton(
              tooltip:
              'Registros nutricionales anteriores',
              onPressed: _authorized && !_saving
                  ? _openLegacy
                  : null,
              icon: const Icon(
                Icons.history_rounded,
              ),
            ),
          ],
          bottom: TabBar(
            labelColor: _accent,
            indicatorColor: _accent,
            tabs: const [
              Tab(
                icon: Icon(
                  Icons.calendar_month_outlined,
                ),
                text: 'Mi plan',
              ),
              Tab(
                icon: Icon(
                  Icons.restaurant_menu_rounded,
                ),
                text: 'Recetas',
              ),
              Tab(
                icon: Icon(
                  Icons.shopping_basket_outlined,
                ),
                text: 'Compras',
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: _content(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());

    _search.dispose();

    super.dispose();
  }
}

// ==================================================
// DIALOGO PARA SELECCIONAR RECETA
// ==================================================

class _RecipePickerDialog extends StatefulWidget {
  final NutritionPlan plan;
  final String title;

  const _RecipePickerDialog({
    required this.plan,
    required this.title,
  });

  @override
  State<_RecipePickerDialog> createState() =>
      _RecipePickerDialogState();
}

class _RecipePickerDialogState
    extends State<_RecipePickerDialog> {
  String _query = '';

  bool _favorites = false;

  @override
  Widget build(BuildContext context) {
    final recipes = widget.plan.searchRecipes(
      _query,
      onlyFavorites: _favorites,
    );

    return AlertDialog(
      title: Text(
        'Planificar ${widget.title.toLowerCase()}',
      ),
      content: SizedBox(
        width: 380,
        height: 340,
        child: Column(
          children: [
            TextField(
              onChanged: (value) {
                setState(() {
                  _query = value;
                });
              },
              decoration: const InputDecoration(
                hintText: 'Buscar recetas...',
                prefixIcon: Icon(
                  Icons.search_rounded,
                ),
              ),
            ),

            const SizedBox(height: 10),

            FilterChip(
              label: const Text(
                'Solo favoritas',
              ),
              selected: _favorites,
              onSelected: (value) {
                setState(() {
                  _favorites = value;
                });
              },
            ),

            const SizedBox(height: 8),

            Expanded(
              child: recipes.isEmpty
                  ? const Center(
                child: Text(
                  'No hay recetas disponibles.',
                  textAlign: TextAlign.center,
                ),
              )
                  : ListView.builder(
                itemCount: recipes.length,
                itemBuilder: (context, index) {
                  final recipe = recipes[index];

                  return ListTile(
                    leading: const Icon(
                      Icons.restaurant_rounded,
                    ),
                    title: Text(recipe.name),
                    subtitle: Text(
                      '${recipe.ingredients.length} '
                          'ingredientes',
                    ),
                    trailing: const Icon(
                      Icons.add_circle_outline,
                    ),
                    onTap: () {
                      Navigator.pop(
                        context,
                        recipe.id,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

// ==================================================
// EDITOR DE RECETAS
// ==================================================

class _RecipeEditorDialog extends StatefulWidget {
  final MealRecipe? recipe;
  final String id;

  const _RecipeEditorDialog({
    required this.recipe,
    required this.id,
  });

  @override
  State<_RecipeEditorDialog> createState() =>
      _RecipeEditorDialogState();
}

class _RecipeEditorDialogState
    extends State<_RecipeEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _ingredients;
  late final TextEditingController _instructions;

  @override
  void initState() {
    super.initState();

    final recipe = widget.recipe;

    _name = TextEditingController(
      text: recipe?.name ?? '',
    );

    _ingredients = TextEditingController(
      text: recipe?.ingredients.join('\n') ?? '',
    );

    _instructions = TextEditingController(
      text: recipe?.instructions ?? '',
    );
  }

  List<String> _ingredientList(String text) {
    return text
        .split('\n')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  void _finish() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final recipe = MealRecipe(
      id: widget.id,
      name: _name.text.trim(),
      ingredients: _ingredientList(
        _ingredients.text,
      ),
      instructions: _instructions.text.trim(),
      favorite:
      widget.recipe?.favorite ?? false,
    );

    Navigator.pop(context, recipe);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.recipe == null
            ? 'Nueva receta'
            : 'Editar receta',
      ),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 80,
                textCapitalization:
                TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la receta',
                  prefixIcon: Icon(
                    Icons.restaurant_menu_rounded,
                  ),
                ),
                validator: (value) {
                  if (value == null ||
                      value.trim().isEmpty) {
                    return 'Escribe un nombre.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 14),

              TextFormField(
                controller: _ingredients,
                minLines: 4,
                maxLines: 7,
                maxLength: 3000,
                decoration: const InputDecoration(
                  labelText: 'Ingredientes',
                  alignLabelWithHint: true,
                  hintText:
                  'Avena\nLeche\nPlátano',
                  helperText:
                  'Escribe un ingrediente por línea.',
                  helperMaxLines: 3,
                ),
                validator: (value) {
                  final items = _ingredientList(
                    value ?? '',
                  );

                  if (items.isEmpty) {
                    return 'Añade algún ingrediente.';
                  }

                  if (items.length > 30) {
                    return 'Máximo 30 ingredientes.';
                  }

                  if (items.any(
                        (item) => item.length > 100,
                  )) {
                    return 'Máximo 100 caracteres '
                        'por ingrediente.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 14),

              TextFormField(
                controller: _instructions,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText:
                  'Preparación (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _finish,
          child: const Text('Guardar receta'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _ingredients.dispose();
    _instructions.dispose();

    super.dispose();
  }
}

// ==================================================
// ILUSTRACION VECTORIAL DE ALIMENTACION
// ==================================================

class _FoodArtwork extends CustomPainter {
  const _FoodArtwork();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    canvas.save();

    canvas.scale(
      size.width / 110,
      size.height / 110,
    );

    final paint = Paint()
      ..isAntiAlias = true;

    // Sombra.

    paint.color = Colors.black.withValues(
      alpha: 0.15,
    );

    canvas.drawCircle(
      const Offset(55, 59),
      44,
      paint,
    );

    // Plato.

    paint.color = const Color(0xFFF9FAF5);

    canvas.drawCircle(
      const Offset(55, 55),
      44,
      paint,
    );

    paint.color = const Color(0xFFDCEADD);

    canvas.drawCircle(
      const Offset(55, 55),
      34,
      paint,
    );

    // Hojas de vegetales.

    const leaves = [
      Offset(33, 37),
      Offset(51, 30),
      Offset(69, 38),
      Offset(33, 58),
      Offset(52, 51),
      Offset(72, 63),
      Offset(47, 76),
    ];

    for (var i = 0; i < leaves.length; i++) {
      final center = leaves[i];

      canvas.save();

      canvas.translate(
        center.dx,
        center.dy,
      );

      canvas.rotate(i * 0.7);

      paint.color = i.isEven
          ? const Color(0xFF53A56B)
          : const Color(0xFF80BE73);

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: 23,
          height: 13,
        ),
        paint,
      );

      canvas.restore();
    }

    // Tomates.

    const tomatoes = [
      Offset(41, 43),
      Offset(67, 50),
      Offset(32, 70),
      Offset(65, 76),
    ];

    for (final center in tomatoes) {
      paint.color = const Color(0xFFE98568);

      canvas.drawCircle(
        center,
        8,
        paint,
      );

      paint.color = const Color(0xFFFFC19D);

      canvas.drawCircle(
        center.translate(-1, -1),
        3,
        paint,
      );
    }

    // Detalles adicionales.

    paint.color = const Color(0xFFF3D694);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(48, 39, 20, 13),
        const Radius.circular(4),
      ),
      paint,
    );

    paint.color = const Color(0xFFE4BD7D);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(41, 59, 22, 12),
        const Radius.circular(4),
      ),
      paint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(
      covariant _FoodArtwork oldDelegate,
      ) {
    return false;
  }
}