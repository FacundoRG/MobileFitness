import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/services/app_preferences.dart';
import '../../core/services/firestore_service.dart';
import '../../shared/models/wellness_log.dart';
import '../../shared/widgets/tracker_screen.dart';

import 'nutrition_catalog.dart';
import 'nutrition_legacy_models.dart';
import 'nutrition_legacy_storage.dart';

const _green = Color(0xFF287A57);

enum _NutritionTab { home, recipes, planner, shopping, diary }

enum _RecipeAction { plan, register }

Color _mealColor(MealCategory category) {
  return switch (category) {
    MealCategory.breakfast => const Color(0xFF98672C),
    MealCategory.lunch => const Color(0xFF32835B),
    MealCategory.dinner => const Color(0xFF7257BE),
    MealCategory.smoothie => const Color(0xFFB54E78),
    MealCategory.snack => const Color(0xFFB16D37),
  };
}

IconData _mealIcon(MealCategory category) {
  return switch (category) {
    MealCategory.breakfast => Icons.breakfast_dining_rounded,
    MealCategory.lunch => Icons.restaurant_rounded,
    MealCategory.dinner => Icons.dinner_dining_rounded,
    MealCategory.smoothie => Icons.local_drink_rounded,
    MealCategory.snack => Icons.bakery_dining_rounded,
  };
}

Color _readable(BuildContext context, Color color) {
  if (Theme.of(context).brightness == Brightness.dark) {
    return Color.lerp(color, Colors.white, 0.45)!;
  }

  return color;
}

String _normalize(String value) {
  return value
      .toLowerCase()
      .replaceAll('Ã¡', 'a')
      .replaceAll('Ã©', 'e')
      .replaceAll('Ã­', 'i')
      .replaceAll('Ã³', 'o')
      .replaceAll('Ãº', 'u')
      .trim();
}

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final _preferences = AppPreferences.instance;
  final _service = FirestoreService();

  final _search = TextEditingController();

  NutritionStorage? _storage;

  NutritionData _data = const NutritionData();

  Stream<List<WellnessLog>>? _logs;

  _NutritionTab _selected = _NutritionTab.home;

  MealCategory? _category;

  bool _onlyFavorites = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;

  late DateTime _week;

  int _selectedDay = 0;

  static const _days = ['Lun', 'Mar', 'MiÃ©', 'Jue', 'Vie', 'SÃ¡b', 'Dom'];

  static const _months = [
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

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations || _preferences.reduceMotion;

  bool get _canEdit =>
      !_loading &&
      !_loadFailed &&
      !_saving &&
      _storage != null &&
      FirebaseAuth.instance.currentUser?.uid == _storage!.userId;

  Color get _accent => _readable(context, _green);

  DateTime get _date =>
      DateTime(_week.year, _week.month, _week.day + _selectedDay);

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _week = nutritionWeekStart(now);
    _selectedDay = now.weekday - 1;

    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      _storage = NutritionStorage.forCurrentUser();
      _logs = _service.watchLogs();
    }

    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });

    try {
      if (_storage == null) {
        throw StateError('No existe una sesiÃ³n activa.');
      }

      final data = await _storage!.load();

      if (!mounted) return;

      setState(() {
        _data = data;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadFailed = true;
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

  Future<bool> _save(NutritionData data) async {
    if (!_canEdit) {
      return false;
    }

    setState(() {
      _saving = true;
    });

    try {
      await _storage!.save(data);

      if (!mounted) return false;

      setState(() {
        _data = data;
      });

      return true;
    } catch (_) {
      _message('No se pudieron guardar los cambios.');

      return false;
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _select(_NutritionTab tab) {
    setState(() {
      _selected = tab;
    });
  }

  void _openCategory(MealCategory? category) {
    setState(() {
      _category = category;
      _onlyFavorites = false;
      _search.clear();
      _selected = _NutritionTab.recipes;
    });
  }

  void _openFavorites() {
    setState(() {
      _category = null;
      _onlyFavorites = true;
      _search.clear();
      _selected = _NutritionTab.recipes;
    });
  }

  Future<void> _toggleFavorite(NutritionRecipe recipe) async {
    if (!_canEdit) return;

    final favorites = {..._data.favorites};

    final removed = favorites.remove(recipe.id);

    if (!removed) {
      favorites.add(recipe.id);
    }

    await _save(_data.copyWith(favorites: favorites));
  }

  Future<void> _assignRecipe(
    DateTime date,
    MealSlot slot,
    NutritionRecipe recipe,
  ) async {
    if (!_canEdit) return;

    final plan = {..._data.mealPlan};

    plan[nutritionPlanKey(date, slot)] = recipe.id;

    final success = await _save(_data.copyWith(mealPlan: plan));

    if (success) {
      _message('Comida aÃ±adida a tu planificaciÃ³n.');
    }
  }

  Future<void> _removeRecipe(DateTime date, MealSlot slot) async {
    if (!_canEdit) return;

    final plan = {..._data.mealPlan};

    plan.remove(nutritionPlanKey(date, slot));

    await _save(_data.copyWith(mealPlan: plan));
  }

  NutritionRecipe? _plannedRecipe(DateTime date, MealSlot slot) {
    final id = _data.mealPlan[nutritionPlanKey(date, slot)];

    if (id == null) return null;

    return NutritionCatalog.find(id);
  }

  Future<void> _pickRecipe(MealSlot slot) async {
    if (!_canEdit) return;

    final date = _date;

    final preferred = switch (slot) {
      MealSlot.breakfast => MealCategory.breakfast,
      MealSlot.lunch => MealCategory.lunch,
      MealSlot.snack => MealCategory.snack,
      MealSlot.dinner => MealCategory.dinner,
    };

    final ordered = [
      ...NutritionCatalog.recipes.where(
        (recipe) => recipe.category == preferred,
      ),
      ...NutritionCatalog.recipes.where(
        (recipe) => recipe.category != preferred,
      ),
    ];

    final result = await showModalBottomSheet<NutritionRecipe>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    'Selecciona tu ${slot.label.toLowerCase()}',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: ordered.length,
                    itemBuilder: (context, index) {
                      final recipe = ordered[index];

                      return ListTile(
                        leading: CircleAvatar(
                          child: Icon(_mealIcon(recipe.category)),
                        ),
                        title: Text(recipe.name),
                        subtitle: Text(
                          '${recipe.category.label} Â· '
                          '${recipe.minutes} min',
                        ),
                        trailing: const Icon(Icons.add_circle_outline_rounded),
                        onTap: () {
                          Navigator.pop(sheetContext, recipe);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || result == null) return;

    await _assignRecipe(date, slot, result);
  }

  Future<void> _chooseSlot(NutritionRecipe recipe) async {
    if (!_canEdit) return;

    final date = _date;

    final slot = await showModalBottomSheet<MealSlot>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'AÃ±adir al ${date.day} de '
                  '${_months[date.month - 1]}',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              for (final item in MealSlot.values)
                ListTile(
                  title: Text(item.label),
                  subtitle: Text(
                    _plannedRecipe(date, item)?.name ?? 'Sin planificar',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetContext, item);
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (!mounted || slot == null) return;

    await _assignRecipe(date, slot, recipe);
  }

  Future<void> _openRecipe(NutritionRecipe recipe) async {
    final action = await Navigator.push<_RecipeAction>(
      context,
      MaterialPageRoute(
        builder: (_) => _RecipeDetails(
          recipe: recipe,
          canPlan: _canEdit,
          reducedMotion: _reduced,
        ),
      ),
    );

    if (!mounted || action == null) return;

    switch (action) {
      case _RecipeAction.plan:
        await _chooseSlot(recipe);
        break;

      case _RecipeAction.register:
        await _openRegister();
        break;
    }
  }

  Future<void> _openRegister() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const TrackerScreen(kind: LogKind.nutrition),
      ),
    );
  }

  void _changeWeek(int direction) {
    setState(() {
      _week = DateTime(_week.year, _week.month, _week.day + direction * 7);
    });
  }

  List<NutritionRecipe> _weeklyRecipes() {
    final recipes = <NutritionRecipe>[];

    for (var index = 0; index < 7; index++) {
      final date = DateTime(_week.year, _week.month, _week.day + index);

      for (final slot in MealSlot.values) {
        final recipe = _plannedRecipe(date, slot);

        if (recipe != null) {
          recipes.add(recipe);
        }
      }
    }

    return recipes;
  }

  List<NutritionShoppingItem> _shoppingItems() {
    final grouped = <String, List<String>>{};
    final names = <String, String>{};

    for (final recipe in _weeklyRecipes()) {
      for (final ingredient in recipe.ingredients) {
        final key = _normalize(ingredient.name);

        names[key] = ingredient.name;

        grouped.putIfAbsent(key, () => <String>[]).add(ingredient.amount);
      }
    }

    final items = grouped.entries.map((entry) {
      return NutritionShoppingItem(
        name: names[entry.key]!,
        amounts: entry.value,
      );
    }).toList();

    items.sort((a, b) => _normalize(a.name).compareTo(_normalize(b.name)));

    return items;
  }

  String _shoppingKey(NutritionShoppingItem item) {
    return '${nutritionDateKey(_week)}|${item.id}';
  }

  Future<void> _toggleShopping(NutritionShoppingItem item) async {
    if (!_canEdit) return;

    final checked = {..._data.checkedItems};
    final key = _shoppingKey(item);

    if (!checked.remove(key)) {
      checked.add(key);
    }

    await _save(_data.copyWith(checkedItems: checked));
  }

  Future<void> _resetShopping() async {
    if (!_canEdit) return;

    final prefix = '${nutritionDateKey(_week)}|';

    final checked = _data.checkedItems
        .where((key) => !key.startsWith(prefix))
        .toSet();

    await _save(_data.copyWith(checkedItems: checked));
  }

  Widget _heading(String title, {String? action, VoidCallback? onTap}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        if (action != null) TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }

  Widget _tabs() {
    const labels = ['Inicio', 'Recetas', 'Plan semanal', 'Compras', 'Diario'];

    const icons = [
      Icons.home_outlined,
      Icons.menu_book_rounded,
      Icons.calendar_month_outlined,
      Icons.shopping_basket_outlined,
      Icons.edit_note_rounded,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < _NutritionTab.values.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(icons[i], size: 19),
                label: Text(labels[i]),
                selected: _selected == _NutritionTab.values[i],
                onSelected: (_) {
                  _select(_NutritionTab.values[i]);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _hero() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF236C4B), Color(0xFF438D70)],
        ),
        boxShadow: [
          BoxShadow(
            color: _green.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -25,
            bottom: -40,
            child: Transform.rotate(
              angle: -0.25,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(60),
                ),
              ),
            ),
          ),

          Positioned(
            right: 18,
            top: 22,
            child: Transform.rotate(
              angle: -0.20,
              child: Icon(
                Icons.restaurant_menu_rounded,
                size: 92,
                color: Colors.white.withValues(alpha: 0.15),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'INSPIRACIÃ“N DEL DÃA',
                  style: TextStyle(
                    color: Color(0xFFE1F5E8),
                    letterSpacing: 1.1,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Fresco y natural',
                  style: TextStyle(
                    fontSize: 28,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Descubre nuevas ideas para tus comidas.',
                  style: TextStyle(color: Color(0xFFE6F5EC), height: 1.4),
                ),

                const SizedBox(height: 20),

                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF236C4B),
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => _openCategory(null),
                  icon: const Icon(Icons.explore_outlined),
                  label: const Text('Explorar recetas'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(scheme.surface, color, 0.18)!,
              Color.lerp(scheme.surface, color, 0.04)!,
            ],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Transform.rotate(
                    angle: -0.10,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.13),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        icon,
                        size: 31,
                        color: _readable(context, color),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(subtitle, style: theme.textTheme.bodySmall),

                const SizedBox(height: 10),

                Align(
                  alignment: Alignment.centerRight,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 19,
                    color: _readable(context, color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categories() {
    final cards = [
      for (final category in MealCategory.values)
        _categoryCard(
          title: category.label,
          subtitle:
              '${NutritionCatalog.recipes.where((recipe) => recipe.category == category).length} recetas',
          icon: _mealIcon(category),
          color: _mealColor(category),
          onTap: () => _openCategory(category),
        ),

      _categoryCard(
        title: 'Mis favoritos',
        subtitle: '${_data.favorites.length} guardados',
        icon: Icons.favorite_rounded,
        color: const Color(0xFFB54E78),
        onTap: _openFavorites,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;

        final columns = constraints.maxWidth >= 280 && !largeText ? 2 : 1;

        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  Widget _recipeCard(NutritionRecipe recipe) {
    final theme = Theme.of(context);

    final favorite = _data.favorites.contains(recipe.id);

    final color = _mealColor(recipe.category);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openRecipe(recipe),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: [
                      Color.lerp(theme.colorScheme.surface, color, 0.20)!,
                      theme.colorScheme.surface,
                    ],
                  ),
                ),
                child: Icon(
                  _mealIcon(recipe.category),
                  size: 36,
                  color: _readable(context, color),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      '${recipe.minutes} min Â· '
                      '${recipe.difficulty}',
                      style: theme.textTheme.bodySmall,
                    ),

                    const SizedBox(height: 4),

                    Text(
                      recipe.category.label,
                      style: TextStyle(
                        fontSize: 12,
                        color: _readable(context, color),
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: favorite
                    ? 'Quitar de favoritos'
                    : 'AÃ±adir a favoritos',
                onPressed: _canEdit ? () => _toggleFavorite(recipe) : null,
                icon: AnimatedSwitcher(
                  duration: _reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  child: Icon(
                    favorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    key: ValueKey(favorite),
                    color: favorite
                        ? _readable(context, const Color(0xFFCA527F))
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shortcut({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: _green.withValues(alpha: 0.12),
          child: Icon(icon, color: _accent),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }

  Widget _storageStatus() {
    if (_loading) {
      return const LinearProgressIndicator();
    }

    if (_loadFailed) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.info_outline_rounded),
          title: const Text('No se pudieron cargar tus preferencias.'),
          subtitle: const Text('Puedes seguir explorando las recetas.'),
          trailing: IconButton(
            tooltip: 'Reintentar',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _home() {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Text(
          'MOBILEFITNESS NUTRITION',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: _accent,
          ),
        ),

        const SizedBox(height: 10),

        Text('Alimenta tu bienestar.', style: theme.textTheme.headlineMedium),

        const SizedBox(height: 8),

        const Text('Disfruta, descubre y organiza tus comidas.'),

        const SizedBox(height: 22),

        _hero(),

        const SizedBox(height: 18),

        _storageStatus(),

        const SizedBox(height: 14),

        OutlinedButton.icon(
          onPressed: () => _openCategory(null),
          icon: const Icon(Icons.search_rounded),
          label: const Text('Buscar recetas o ingredientes'),
        ),

        const SizedBox(height: 24),

        _heading('Explorar categorÃ­as'),

        const SizedBox(height: 14),

        _categories(),

        const SizedBox(height: 24),

        _heading(
          'Ideas para tu jornada',
          action: 'Ver todas',
          onTap: () => _openCategory(null),
        ),

        const SizedBox(height: 10),

        _recipeCard(NutritionCatalog.find('banana_oatmeal')!),

        _recipeCard(NutritionCatalog.find('quinoa_salad')!),

        _recipeCard(NutritionCatalog.find('vegetable_soup')!),

        const SizedBox(height: 18),

        _heading('Organiza tu alimentaciÃ³n'),

        const SizedBox(height: 12),

        _shortcut(
          title: 'Mi plan semanal',
          subtitle: 'Organiza las comidas de cada dÃ­a.',
          icon: Icons.calendar_month_rounded,
          onTap: () => _select(_NutritionTab.planner),
        ),

        _shortcut(
          title: 'Lista de compras',
          subtitle: 'Ingredientes de tus comidas planificadas.',
          icon: Icons.shopping_basket_outlined,
          onTap: () => _select(_NutritionTab.shopping),
        ),

        _shortcut(
          title: 'Diario alimentario',
          subtitle: 'Registra y consulta tus comidas.',
          icon: Icons.edit_note_rounded,
          onTap: () => _select(_NutritionTab.diary),
        ),

        const SizedBox(height: 16),

        Text(
          'Las recetas son ideas generales de alimentaciÃ³n. '
          'AdÃ¡ptalas a tus preferencias, alergias y necesidades.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _recipes() {
    final query = _normalize(_search.text);

    final recipes = NutritionCatalog.recipes.where((recipe) {
      final matchesCategory = _category == null || recipe.category == _category;

      final matchesFavorite =
          !_onlyFavorites || _data.favorites.contains(recipe.id);

      final ingredients = recipe.ingredients
          .map((ingredient) => ingredient.name)
          .join(' ');

      final searchable = _normalize(
        '${recipe.name} ${recipe.description} $ingredients',
      );

      return matchesCategory && matchesFavorite && searchable.contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          _onlyFavorites ? 'Mis recetas favoritas' : 'Biblioteca de recetas',
        ),

        const SizedBox(height: 10),

        const Text('Encuentra ideas para cualquier momento del dÃ­a.'),

        const SizedBox(height: 18),

        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Buscar receta o ingrediente...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              tooltip: 'Limpiar bÃºsqueda',
              onPressed: () {
                _search.clear();
                setState(() {});
              },
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ),

        const SizedBox(height: 16),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: _category == null && !_onlyFavorites,
              onSelected: (_) {
                setState(() {
                  _category = null;
                  _onlyFavorites = false;
                });
              },
            ),

            for (final category in MealCategory.values)
              ChoiceChip(
                label: Text(category.label),
                selected: _category == category,
                onSelected: (_) {
                  setState(() {
                    _category = category;
                    _onlyFavorites = false;
                  });
                },
              ),

            FilterChip(
              avatar: const Icon(Icons.favorite_border_rounded, size: 18),
              label: const Text('Favoritos'),
              selected: _onlyFavorites,
              onSelected: (value) {
                setState(() {
                  _onlyFavorites = value;

                  if (value) {
                    _category = null;
                  }
                });
              },
            ),
          ],
        ),

        const SizedBox(height: 20),

        _storageStatus(),

        const SizedBox(height: 12),

        Text('${recipes.length} recetas disponibles'),

        const SizedBox(height: 12),

        if (recipes.isEmpty)
          _empty(
            Icons.search_off_rounded,
            'No se encontraron recetas.',
            'Prueba con otros filtros o ingredientes.',
          )
        else
          for (final recipe in recipes) _recipeCard(recipe),
      ],
    );
  }

  Widget _weekHeader() {
    final end = DateTime(_week.year, _week.month, _week.day + 6);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Semana anterior',
              onPressed: _saving ? null : () => _changeWeek(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),

            Expanded(
              child: Text(
                '${_week.day} ${_months[_week.month - 1]}'
                ' â€“ ${end.day} ${_months[end.month - 1]}\n'
                '${_week.year == end.year ? _week.year : '${_week.year} / ${end.year}'}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),

            IconButton(
              tooltip: 'Semana siguiente',
              onPressed: _saving ? null : () => _changeWeek(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _daySelector() {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < 7; index++)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Semantics(
                button: true,
                selected: _selectedDay == index,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    setState(() {
                      _selectedDay = index;
                    });
                  },
                  child: AnimatedContainer(
                    duration: _reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    width: 49,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: _selectedDay == index
                          ? _green
                          : theme.colorScheme.surface,
                    ),
                    child: Column(
                      children: [
                        Text(
                          _days[index],
                          style: TextStyle(
                            fontSize: 11,
                            color: _selectedDay == index
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                          ),
                        ),

                        const SizedBox(height: 6),

                        Text(
                          '${DateTime(_week.year, _week.month, _week.day + index).day}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _selectedDay == index
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  IconData _slotIcon(MealSlot slot) {
    return switch (slot) {
      MealSlot.breakfast => Icons.breakfast_dining_rounded,
      MealSlot.lunch => Icons.restaurant_rounded,
      MealSlot.snack => Icons.bakery_dining_rounded,
      MealSlot.dinner => Icons.dinner_dining_rounded,
    };
  }

  Widget _mealSlot(MealSlot slot) {
    final recipe = _plannedRecipe(_date, slot);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: _green.withValues(alpha: 0.12),
          child: Icon(_slotIcon(slot), color: _accent),
        ),
        title: Text(
          slot.label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(recipe?.name ?? 'Sin planificar'),
        onTap: recipe != null
            ? () => _openRecipe(recipe)
            : _canEdit
            ? () => _pickRecipe(slot)
            : null,
        trailing: recipe == null
            ? IconButton(
                tooltip: 'AÃ±adir ${slot.label.toLowerCase()}',
                onPressed: _canEdit ? () => _pickRecipe(slot) : null,
                icon: Icon(Icons.add_circle_outline_rounded, color: _accent),
              )
            : PopupMenuButton<String>(
                enabled: _canEdit,
                onSelected: (value) {
                  if (value == 'change') {
                    _pickRecipe(slot);
                  } else if (value == 'remove') {
                    _removeRecipe(_date, slot);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'change', child: Text('Cambiar receta')),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text('Quitar del plan'),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _planner() {
    final planned = _weeklyRecipes().length;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading('Mi plan semanal'),

        const SizedBox(height: 8),

        const Text('Elige libremente quÃ© preparar cada dÃ­a.'),

        const SizedBox(height: 16),

        _storageStatus(),

        const SizedBox(height: 12),

        _weekHeader(),

        const SizedBox(height: 16),

        _daySelector(),

        const SizedBox(height: 24),

        Text(
          '${_date.day} de ${_months[_date.month - 1]}',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 14),

        for (final slot in MealSlot.values) _mealSlot(slot),

        const SizedBox(height: 14),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shopping_basket_rounded, color: _accent, size: 32),

                const SizedBox(height: 12),

                Text(
                  '$planned comidas planificadas',
                  style: Theme.of(context).textTheme.titleLarge,
                ),

                const SizedBox(height: 8),

                const Text(
                  'Consulta los ingredientes necesarios '
                  'para preparar las recetas de esta semana.',
                ),

                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      _select(_NutritionTab.shopping);
                    },
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: const Text('Ver lista de compras'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        const Text(
          'Puedes dejar espacios vacÃ­os. '
          'No es obligatorio planificar todas las comidas.',
        ),
      ],
    );
  }

  Widget _shopping() {
    final items = _shoppingItems();

    final completed = items
        .where((item) => _data.checkedItems.contains(_shoppingKey(item)))
        .length;

    final progress = items.isEmpty ? 0.0 : completed / items.length;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading('Mi lista de compras'),

        const SizedBox(height: 8),

        const Text(
          'Los ingredientes se generan automÃ¡ticamente '
          'a partir de tu plan semanal.',
        ),

        const SizedBox(height: 16),

        _storageStatus(),

        const SizedBox(height: 10),

        _weekHeader(),

        const SizedBox(height: 18),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$completed de ${items.length} ingredientes',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),

                    Icon(Icons.shopping_cart_rounded, color: _accent, size: 30),
                  ],
                ),

                const SizedBox(height: 14),

                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration: _reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 400),
                  builder: (context, value, child) {
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 9,
                      color: _green,
                      borderRadius: BorderRadius.circular(20),
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

        if (items.isEmpty)
          _empty(
            Icons.shopping_basket_outlined,
            'Tu lista estÃ¡ vacÃ­a.',
            'AÃ±ade recetas al plan semanal para generar '
                'los ingredientes.',
          )
        else
          for (final item in items)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                value: _data.checkedItems.contains(_shoppingKey(item)),
                onChanged: _canEdit ? (_) => _toggleShopping(item) : null,
                title: Text(
                  item.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: _data.checkedItems.contains(_shoppingKey(item))
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
                subtitle: Text(item.description),
              ),
            ),

        const SizedBox(height: 12),

        if (items.isNotEmpty)
          OutlinedButton.icon(
            onPressed: _canEdit ? _resetShopping : null,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Desmarcar ingredientes'),
          ),

        const SizedBox(height: 12),

        FilledButton.icon(
          onPressed: () {
            _select(_NutritionTab.planner);
          },
          icon: const Icon(Icons.calendar_month_rounded),
          label: const Text('Editar mi planificaciÃ³n'),
        ),

        const SizedBox(height: 16),

        const Text(
          'Las cantidades corresponden a las porciones '
          'completas de cada receta. Ajusta la compra segÃºn '
          'las personas que comerÃ¡n y los ingredientes '
          'que ya tengas en casa.',
        ),
      ],
    );
  }

  Widget _diary() {
    return StreamBuilder<List<WellnessLog>>(
      stream: _logs,
      builder: (context, snapshot) {
        final records = (snapshot.data ?? <WellnessLog>[])
            .where((log) => log.kind == LogKind.nutrition)
            .toList();

        records.sort((a, b) => b.day.compareTo(a.day));

        final todayKey = dayKey(DateTime.now());

        final today = records.where((log) => log.day == todayKey).length;

        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            _heading('Mi diario alimentario'),

            const SizedBox(height: 10),

            const Text('Registra tus comidas y consulta tu historial.'),

            const SizedBox(height: 20),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.restaurant_rounded, color: _accent, size: 40),

                    const SizedBox(height: 14),

                    const Text('Registros de hoy'),

                    const SizedBox(height: 6),

                    Text(
                      snapshot.hasData && !snapshot.hasError ? '$today' : 'â€”',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),

                    const SizedBox(height: 18),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _openRegister,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Registrar una comida'),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            _heading('Historial de comidas'),

            const SizedBox(height: 12),

            if (_logs == null)
              const Text('Debes iniciar sesiÃ³n.')
            else if (snapshot.hasError)
              _empty(
                Icons.cloud_off_rounded,
                'No se pudo cargar el historial.',
                'Comprueba tu conexiÃ³n a Internet.',
              )
            else if (!snapshot.hasData)
              const Center(child: CircularProgressIndicator())
            else if (records.isEmpty)
              _empty(
                Icons.menu_book_outlined,
                'TodavÃ­a no tienes registros.',
                'Tu historial aparecerÃ¡ aquÃ­ despuÃ©s '
                    'de registrar una comida.',
              )
            else
              for (final log in records)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _green.withValues(alpha: 0.12),
                      child: Icon(
                        Icons.restaurant_menu_rounded,
                        color: _accent,
                      ),
                    ),
                    title: Text(log.label),
                    subtitle: Text(log.day == todayKey ? 'Hoy' : log.day),
                  ),
                ),

            if (snapshot.hasError)
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _logs = _service.watchLogs();
                  });
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
          ],
        );
      },
    );
  }

  Widget _empty(IconData icon, String title, String description) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 46, color: _accent),

            const SizedBox(height: 16),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 8),

            Text(description, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    return switch (_selected) {
      _NutritionTab.home => _home(),
      _NutritionTab.recipes => _recipes(),
      _NutritionTab.planner => _planner(),
      _NutritionTab.shopping => _shopping(),
      _NutritionTab.diary => _diary(),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_storage != null &&
        FirebaseAuth.instance.currentUser?.uid != _storage!.userId) {
      return Scaffold(
        appBar: AppBar(title: const Text('AlimentaciÃ³n')),
        body: const Center(
          child: Text(
            'La sesiÃ³n ha cambiado. '
            'Vuelve a abrir este apartado.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('AlimentaciÃ³n'),
        actions: [
          IconButton(
            tooltip: 'Mis recetas favoritas',
            onPressed: _openFavorites,
            icon: const Icon(Icons.favorite_border_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _tabs(),

            if (_saving) const LinearProgressIndicator(),

            Expanded(
              child: AnimatedSwitcher(
                duration: _reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey(_selected),
                  child: _content(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _search.dispose();

    super.dispose();
  }
}

// ==================================================
// DETALLE DE UNA RECETA
// ==================================================

class _RecipeDetails extends StatelessWidget {
  final NutritionRecipe recipe;
  final bool canPlan;
  final bool reducedMotion;

  const _RecipeDetails({
    required this.recipe,
    required this.canPlan,
    required this.reducedMotion,
  });

  Widget _metric(
    BuildContext context,
    String title,
    String value,
    IconData icon,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Icon(icon, color: _readable(context, _green), size: 27),

            const SizedBox(height: 8),

            Text(
              value,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: 5),

            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _artwork(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _mealColor(recipe.category);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reducedMotion ? 1 : 0, end: 1),
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.94 + value * 0.06, child: child),
        );
      },
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(scheme.surface, color, 0.23)!, scheme.surface],
          ),
        ),
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.18,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(44),
                    color: color.withValues(alpha: 0.11),
                  ),
                ),
              ),

              Container(
                width: 126,
                height: 126,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(38),
                  color: scheme.surface,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.18),
                      blurRadius: 30,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Icon(
                  _mealIcon(recipe.category),
                  size: 70,
                  color: _readable(context, color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de receta')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _artwork(context),

            const SizedBox(height: 24),

            Text(
              recipe.category.label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _readable(context, _mealColor(recipe.category)),
              ),
            ),

            const SizedBox(height: 8),

            Text(recipe.name, style: theme.textTheme.headlineLarge),

            const SizedBox(height: 10),

            Text(recipe.description),

            const SizedBox(height: 24),

            LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    constraints.maxWidth >= 290 &&
                        MediaQuery.textScalerOf(context).scale(16) <= 22
                    ? 3
                    : 1;

                final width =
                    (constraints.maxWidth - (columns - 1) * 10) / columns;

                final cards = [
                  _metric(
                    context,
                    'Tiempo',
                    '${recipe.minutes} min',
                    Icons.timer_outlined,
                  ),

                  _metric(
                    context,
                    'Porciones',
                    '${recipe.servings}',
                    Icons.people_outline_rounded,
                  ),

                  _metric(
                    context,
                    'Dificultad',
                    recipe.difficulty,
                    Icons.restaurant_menu_rounded,
                  ),
                ];

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final card in cards)
                      SizedBox(width: width, child: card),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            Text('Ingredientes', style: theme.textTheme.titleLarge),

            const SizedBox(height: 14),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    for (final ingredient in recipe.ingredients)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                        ),
                        leading: Icon(
                          Icons.check_circle_outline_rounded,
                          color: _readable(context, _green),
                        ),
                        title: Text(ingredient.name),
                        subtitle: Text(ingredient.amount),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            Text('PreparaciÃ³n', style: theme.textTheme.titleLarge),

            const SizedBox(height: 16),

            for (var i = 0; i < recipe.instructions.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(radius: 16, child: Text('${i + 1}')),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Text(
                        recipe.instructions[i],
                        style: const TextStyle(height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.info_outline_rounded),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'InformaciÃ³n sobre alÃ©rgenos',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    Text(
                      recipe.allergens.isEmpty
                          ? 'No se han listado alÃ©rgenos '
                                'especÃ­ficos para esta receta.'
                          : recipe.allergens.join(', '),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Revisa las etiquetas de todos los '
                      'ingredientes y posibles contactos '
                      'cruzados si tienes alguna alergia.',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 54)),
              onPressed: canPlan
                  ? () {
                      Navigator.pop(context, _RecipeAction.plan);
                    }
                  : null,
              icon: const Icon(Icons.calendar_month_rounded),
              label: const Text('AÃ±adir al plan semanal'),
            ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context, _RecipeAction.register);
              },
              icon: const Icon(Icons.edit_note_rounded),
              label: const Text('Abrir registro de comida'),
            ),

            const SizedBox(height: 10),

            const Text(
              'Planificar una receta no significa que '
              'ya la hayas consumido. Registra Ãºnicamente '
              'las comidas que realmente hayas realizado.',
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

