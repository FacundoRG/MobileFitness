enum MealCategory { breakfast, lunch, dinner, smoothie, snack }

extension MealCategoryInfo on MealCategory {
  String get label {
    return switch (this) {
      MealCategory.breakfast => 'Desayunos',
      MealCategory.lunch => 'Almuerzos',
      MealCategory.dinner => 'Cenas',
      MealCategory.smoothie => 'Licuados',
      MealCategory.snack => 'Meriendas',
    };
  }
}

enum MealSlot { breakfast, lunch, snack, dinner }

extension MealSlotInfo on MealSlot {
  String get label {
    return switch (this) {
      MealSlot.breakfast => 'Desayuno',
      MealSlot.lunch => 'Almuerzo',
      MealSlot.snack => 'Merienda',
      MealSlot.dinner => 'Cena',
    };
  }
}

class RecipeIngredient {
  final String name;
  final String amount;

  const RecipeIngredient({required this.name, required this.amount});
}

class NutritionRecipe {
  final String id;
  final String name;
  final String description;

  final MealCategory category;

  final int minutes;
  final int servings;

  final String difficulty;

  final List<RecipeIngredient> ingredients;
  final List<String> instructions;
  final List<String> allergens;

  const NutritionRecipe({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.minutes,
    required this.servings,
    required this.ingredients,
    required this.instructions,
    this.difficulty = 'Fácil',
    this.allergens = const [],
  });
}

class NutritionData {
  final Set<String> favorites;
  final Map<String, String> mealPlan;
  final Set<String> checkedItems;

  const NutritionData({
    this.favorites = const {},
    this.mealPlan = const {},
    this.checkedItems = const {},
  });

  NutritionData copyWith({
    Set<String>? favorites,
    Map<String, String>? mealPlan,
    Set<String>? checkedItems,
  }) {
    return NutritionData(
      favorites: favorites ?? this.favorites,
      mealPlan: mealPlan ?? this.mealPlan,
      checkedItems: checkedItems ?? this.checkedItems,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'favorites': favorites.toList(),
      'mealPlan': mealPlan,
      'checkedItems': checkedItems.toList(),
    };
  }

  factory NutritionData.fromJson(Map<String, dynamic> json) {
    final rawFavorites = json['favorites'];
    final rawPlan = json['mealPlan'];
    final rawChecked = json['checkedItems'];

    return NutritionData(
      favorites: rawFavorites is List
          ? rawFavorites.whereType<String>().toSet()
          : <String>{},

      mealPlan: rawPlan is Map
          ? {
              for (final entry in rawPlan.entries)
                if (entry.key is String && entry.value is String)
                  entry.key as String: entry.value as String,
            }
          : <String, String>{},

      checkedItems: rawChecked is List
          ? rawChecked.whereType<String>().toSet()
          : <String>{},
    );
  }
}

class NutritionShoppingItem {
  final String name;
  final List<String> amounts;

  const NutritionShoppingItem({required this.name, required this.amounts});

  String get description {
    final grouped = <String, int>{};

    for (final amount in amounts) {
      grouped[amount] = (grouped[amount] ?? 0) + 1;
    }

    return grouped.entries
        .map((entry) {
          if (entry.value == 1) {
            return entry.key;
          }

          return '${entry.value} × ${entry.key}';
        })
        .join(' + ');
  }

  String get id {
    final sorted = [...amounts]..sort();

    return '${name.toLowerCase()}|${sorted.join("|")}';
  }
}

DateTime nutritionWeekStart(DateTime date) {
  return DateTime(date.year, date.month, date.day - (date.weekday - 1));
}

String nutritionDateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

String nutritionPlanKey(DateTime date, MealSlot slot) {
  return '${nutritionDateKey(date)}|${slot.name}';
}
