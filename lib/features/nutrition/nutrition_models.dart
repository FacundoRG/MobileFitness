// ==================================================
// MOBILEFITNESS NUTRITION PRO
// MODELOS Y LOGICA DE ALIMENTACION
// ==================================================

enum MealSlot {
  breakfast,
  lunch,
  snack,
  dinner,
}

extension MealSlotInfo on MealSlot {
  String get label => switch (this) {
    MealSlot.breakfast => 'Desayuno',
    MealSlot.lunch => 'Almuerzo',
    MealSlot.snack => 'Merienda',
    MealSlot.dinner => 'Cena',
  };
}

// ==================================================
// FECHAS Y SEMANAS
// ==================================================

String nutritionDateKey(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

DateTime nutritionWeekStart(DateTime date) {
  return DateTime(
    date.year,
    date.month,
    date.day - date.weekday + 1,
  );
}

DateTime nutritionAddDays(
    DateTime date,
    int days,
    ) {
  return DateTime(
    date.year,
    date.month,
    date.day + days,
  );
}

String nutritionSearchKey(String text) {
  return text
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll(RegExp(r'\s+'), ' ');
}

// ==================================================
// RECETAS
// ==================================================

class MealRecipe {
  final String id;
  final String name;
  final List<String> ingredients;
  final String instructions;
  final bool favorite;

  const MealRecipe({
    required this.id,
    required this.name,
    required this.ingredients,
    this.instructions = '',
    this.favorite = false,
  });

  MealRecipe copyWith({
    String? name,
    List<String>? ingredients,
    String? instructions,
    bool? favorite,
  }) {
    return MealRecipe(
      id: id,
      name: name ?? this.name,
      ingredients: ingredients ?? this.ingredients,
      instructions: instructions ?? this.instructions,
      favorite: favorite ?? this.favorite,
    );
  }

  bool matches(String query) {
    final search = nutritionSearchKey(query);

    if (search.isEmpty) return true;

    final content = nutritionSearchKey(
      '$name ${ingredients.join(' ')}',
    );

    return search.split(' ').every(content.contains);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'ingredients': ingredients,
      'instructions': instructions,
      'favorite': favorite,
    };
  }

  factory MealRecipe.fromMap(
      Map<String, dynamic> map,
      ) {
    return MealRecipe(
      id: map['id'] as String,
      name: map['name'] as String,
      ingredients: List<String>.from(
        map['ingredients'] as List,
      ),
      instructions: map['instructions'] as String,
      favorite: map['favorite'] as bool,
    );
  }
}

// ==================================================
// INGREDIENTES DE LA LISTA DE COMPRAS
// ==================================================

class ShoppingIngredient {
  final String key;
  final String name;
  final int occurrences;
  final bool purchased;

  const ShoppingIngredient({
    required this.key,
    required this.name,
    required this.occurrences,
    required this.purchased,
  });
}

// ==================================================
// PLANIFICACION
// ==================================================

class NutritionPlan {
  final List<MealRecipe> recipes;

  // Fecha y tipo de comida -> identificador de receta.
  final Map<String, String> meals;

  // Semana -> ingredientes comprados.
  final Map<String, Set<String>> checked;

  const NutritionPlan({
    this.recipes = const [],
    this.meals = const {},
    this.checked = const {},
  });

  // ================================================
  // RECETAS INICIALES DE EJEMPLO
  // ================================================

  factory NutritionPlan.initial() {
    return const NutritionPlan(
      recipes: [
        MealRecipe(
          id: 'starter_oats',
          name: 'Avena con fruta',
          ingredients: [
            'Avena',
            'Leche',
            'Plátano',
            'Canela',
          ],
          instructions:
          'Cocinar la avena con la leche. '
              'Servir con plátano y canela.',
        ),
        MealRecipe(
          id: 'starter_rice',
          name: 'Arroz con verduras',
          ingredients: [
            'Arroz',
            'Zanahoria',
            'Arvejas',
            'Aceite',
          ],
          instructions:
          'Cocinar el arroz y las verduras. '
              'Mezclar y servir.',
        ),
        MealRecipe(
          id: 'starter_salad',
          name: 'Ensalada de garbanzos',
          ingredients: [
            'Garbanzos cocidos',
            'Tomate',
            'Pepino',
            'Limón',
            'Aceite',
          ],
          instructions:
          'Lavar y cortar las verduras. '
              'Mezclar con los garbanzos cocidos.',
        ),
        MealRecipe(
          id: 'starter_yogurt',
          name: 'Yogur con fruta',
          ingredients: [
            'Yogur',
            'Manzana',
            'Plátano',
          ],
          instructions:
          'Cortar la fruta y mezclar '
              'con el yogur.',
        ),
        MealRecipe(
          id: 'starter_soup',
          name: 'Sopa de verduras',
          ingredients: [
            'Papa',
            'Zanahoria',
            'Cebolla',
            'Agua',
          ],
          instructions:
          'Lavar y cortar las verduras. '
              'Cocinar hasta que estén tiernas.',
        ),
        MealRecipe(
          id: 'starter_egg',
          name: 'Tostadas con huevo',
          ingredients: [
            'Pan',
            'Huevo',
            'Tomate',
          ],
          instructions:
          'Tostar el pan y cocinar '
              'completamente el huevo. '
              'Acompañar con tomate.',
        ),
      ],
    );
  }

  NutritionPlan copyWith({
    List<MealRecipe>? recipes,
    Map<String, String>? meals,
    Map<String, Set<String>>? checked,
  }) {
    return NutritionPlan(
      recipes: recipes ?? this.recipes,
      meals: meals ?? this.meals,
      checked: checked ?? this.checked,
    );
  }

  // ================================================
  // IDENTIFICADORES DE COMIDAS
  // ================================================

  String _mealKey(
      DateTime date,
      MealSlot slot,
      ) {
    return '${nutritionDateKey(date)}|${slot.name}';
  }

  MealRecipe? recipeById(String id) {
    for (final recipe in recipes) {
      if (recipe.id == id) {
        return recipe;
      }
    }

    return null;
  }

  MealRecipe? mealAt(
      DateTime date,
      MealSlot slot,
      ) {
    final id = meals[_mealKey(date, slot)];

    if (id == null) return null;

    return recipeById(id);
  }

  // ================================================
  // ASIGNAR O QUITAR UNA COMIDA
  // ================================================

  NutritionPlan setMeal(
      DateTime date,
      MealSlot slot,
      String? recipeId,
      ) {
    if (recipeId != null &&
        recipeById(recipeId) == null) {
      throw ArgumentError('La receta no existe.');
    }

    final updated = Map<String, String>.of(meals);

    final key = _mealKey(date, slot);

    if (updated[key] == recipeId) {
      return this;
    }

    if (recipeId == null) {
      updated.remove(key);
    } else {
      updated[key] = recipeId;
    }

    final week = nutritionDateKey(
      nutritionWeekStart(date),
    );

    final newChecked =
    Map<String, Set<String>>.of(checked)
      ..remove(week);

    return copyWith(
      meals: updated,
      checked: newChecked,
    );
  }

  // ================================================
  // CREAR O EDITAR RECETAS
  // ================================================

  NutritionPlan saveRecipe(MealRecipe recipe) {
    final name = recipe.name.trim();

    if (recipe.id.trim().isEmpty ||
        name.isEmpty ||
        name.length > 80 ||
        recipe.ingredients.isEmpty ||
        recipe.ingredients.length > 30 ||
        recipe.instructions.length > 1000) {
      throw ArgumentError(
        'Los datos de la receta no son válidos.',
      );
    }

    final ingredients = <String, String>{};

    for (final item in recipe.ingredients) {
      final value = item.trim();

      if (value.isEmpty || value.length > 100) {
        throw ArgumentError(
          'Ingrediente incorrecto.',
        );
      }

      ingredients.putIfAbsent(
        nutritionSearchKey(value),
            () => value,
      );
    }

    final clean = recipe.copyWith(
      name: name,
      ingredients: ingredients.values.toList(),
      instructions: recipe.instructions.trim(),
    );

    final previous = recipeById(recipe.id);

    final updated = [...recipes];

    final index = updated.indexWhere(
          (item) => item.id == recipe.id,
    );

    if (index == -1) {
      updated.add(clean);
    } else {
      updated[index] = clean;
    }

    final ingredientsChanged =
        previous != null &&
            previous.ingredients.join('\n') !=
                clean.ingredients.join('\n');

    return copyWith(
      recipes: updated,
      checked: ingredientsChanged
          ? <String, Set<String>>{}
          : checked,
    );
  }

  // ================================================
  // RECETAS FAVORITAS
  // ================================================

  NutritionPlan toggleFavorite(String id) {
    final recipe = recipeById(id);

    if (recipe == null) {
      throw ArgumentError('La receta no existe.');
    }

    return saveRecipe(
      recipe.copyWith(
        favorite: !recipe.favorite,
      ),
    );
  }

  // ================================================
  // ELIMINAR RECETAS
  // ================================================

  bool isRecipeUsed(String id) {
    return meals.containsValue(id);
  }

  NutritionPlan removeRecipe(String id) {
    if (isRecipeUsed(id)) {
      throw StateError(
        'La receta está incluida en la planificación.',
      );
    }

    return copyWith(
      recipes: recipes
          .where((recipe) => recipe.id != id)
          .toList(),
    );
  }

  // ================================================
  // BUSCADOR
  // ================================================

  List<MealRecipe> searchRecipes(
      String query, {
        bool onlyFavorites = false,
      }) {
    final result = recipes
        .where(
          (recipe) =>
      (!onlyFavorites || recipe.favorite) &&
          recipe.matches(query),
    )
        .toList();

    result.sort(
          (a, b) => nutritionSearchKey(a.name).compareTo(
        nutritionSearchKey(b.name),
      ),
    );

    return result;
  }

  // ================================================
  // PROGRESO DE LA PLANIFICACION
  // ================================================

  int plannedCount(DateTime date) {
    var count = 0;

    for (final slot in MealSlot.values) {
      if (mealAt(date, slot) != null) {
        count++;
      }
    }

    return count;
  }

  int weeklyCount(DateTime date) {
    final start = nutritionWeekStart(date);

    var count = 0;

    for (var i = 0; i < 7; i++) {
      count += plannedCount(
        nutritionAddDays(start, i),
      );
    }

    return count;
  }

  // ================================================
  // GENERAR LISTA AUTOMATICA DE COMPRAS
  // ================================================

  List<ShoppingIngredient> shoppingForWeek(
      DateTime date,
      ) {
    final start = nutritionWeekStart(date);

    final week = nutritionDateKey(start);

    final purchased =
        checked[week] ?? <String>{};

    final names = <String, String>{};
    final counts = <String, int>{};

    for (var i = 0; i < 7; i++) {
      final day = nutritionAddDays(start, i);

      for (final slot in MealSlot.values) {
        final recipe = mealAt(day, slot);

        if (recipe == null) continue;

        final seen = <String>{};

        for (final ingredient in recipe.ingredients) {
          final key = nutritionSearchKey(
            ingredient,
          );

          if (key.isEmpty || !seen.add(key)) {
            continue;
          }

          names.putIfAbsent(
            key,
                () => ingredient.trim(),
          );

          counts.update(
            key,
                (value) => value + 1,
            ifAbsent: () => 1,
          );
        }
      }
    }

    final result = [
      for (final entry in names.entries)
        ShoppingIngredient(
          key: entry.key,
          name: entry.value,
          occurrences: counts[entry.key] ?? 1,
          purchased: purchased.contains(entry.key),
        ),
    ];

    result.sort(
          (a, b) => a.key.compareTo(b.key),
    );

    return result;
  }

  // ================================================
  // MARCAR INGREDIENTES COMPRADOS
  // ================================================

  NutritionPlan setPurchased(
      DateTime date,
      String ingredientKey,
      bool value,
      ) {
    final exists = shoppingForWeek(date).any(
          (item) => item.key == ingredientKey,
    );

    if (!exists) {
      throw ArgumentError(
        'El ingrediente no está en esta semana.',
      );
    }

    final week = nutritionDateKey(
      nutritionWeekStart(date),
    );

    final updated =
    Map<String, Set<String>>.of(checked);

    final items = <String>{
      ...?checked[week],
    };

    if (value) {
      items.add(ingredientKey);
    } else {
      items.remove(ingredientKey);
    }

    updated[week] = items;

    return copyWith(checked: updated);
  }

  NutritionPlan resetShopping(DateTime date) {
    final week = nutritionDateKey(
      nutritionWeekStart(date),
    );

    final updated =
    Map<String, Set<String>>.of(checked)
      ..remove(week);

    return copyWith(checked: updated);
  }

  // ================================================
  // GUARDAR Y RECUPERAR DATOS
  // ================================================

  Map<String, dynamic> toMap() {
    return {
      'version': 1,
      'recipes': [
        for (final recipe in recipes)
          recipe.toMap(),
      ],
      'meals': meals,
      'checked': {
        for (final entry in checked.entries)
          entry.key: entry.value.toList(),
      },
    };
  }

  factory NutritionPlan.fromMap(
      Map<String, dynamic> map,
      ) {
    if (map['version'] != 1) {
      throw const FormatException(
        'Versión de planificación desconocida.',
      );
    }

    final recipes = [
      for (final item in map['recipes'] as List)
        MealRecipe.fromMap(
          Map<String, dynamic>.from(item as Map),
        ),
    ];

    final meals = Map<String, String>.from(
      map['meals'] as Map,
    );

    final checked = <String, Set<String>>{
      for (final entry
      in (map['checked'] as Map).entries)
        entry.key as String: Set<String>.from(
          entry.value as List,
        ),
    };

    final ids = recipes
        .map((recipe) => recipe.id)
        .toSet();

    if (ids.length != recipes.length ||
        meals.values.any(
              (id) => !ids.contains(id),
        )) {
      throw const FormatException(
        'La planificación contiene recetas inválidas.',
      );
    }

    return NutritionPlan(
      recipes: recipes,
      meals: meals,
      checked: checked,
    );
  }
}