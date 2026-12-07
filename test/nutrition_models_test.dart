import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/nutrition/nutrition_models.dart';

void main() {
  final monday = DateTime(2026, 12, 7);

  const recipe = MealRecipe(
    id: 'test_recipe',
    name: 'Avena con plátano',
    ingredients: [
      'Avena',
      'Leche',
      'Plátano',
    ],
    instructions: 'Mezclar y preparar.',
  );

  NutritionPlan createPlan() {
    return const NutritionPlan().saveRecipe(
      recipe,
    );
  }

  // PRUEBA 01

  test('La semana comienza el lunes', () {
    final date = DateTime(2026, 12, 9);

    expect(
      nutritionWeekStart(date),
      monday,
    );
  });

  // PRUEBA 02

  test('Semana que comienza en el año anterior', () {
    expect(
      nutritionDateKey(
        nutritionWeekStart(
          DateTime(2027, 1, 1),
        ),
      ),
      '2026-12-28',
    );
  });

  // PRUEBA 03

  test('Crear una receta personalizada', () {
    final plan = createPlan();

    expect(plan.recipes.length, 1);

    expect(
      plan.recipeById('test_recipe')?.name,
      'Avena con plátano',
    );
  });

  // PRUEBA 04

  test('Buscar recetas ignorando acentos', () {
    final plan = createPlan();

    expect(
      plan.searchRecipes('platano').length,
      1,
    );

    expect(
      plan.searchRecipes('leche').length,
      1,
    );

    expect(
      plan.searchRecipes('tomate'),
      isEmpty,
    );
  });

  // PRUEBA 05

  test('Marcar una receta como favorita', () {
    final plan = createPlan().toggleFavorite(
      recipe.id,
    );

    expect(
      plan.searchRecipes(
        '',
        onlyFavorites: true,
      ).length,
      1,
    );
  });

  // PRUEBA 06

  test('Añadir una comida al calendario', () {
    final plan = createPlan().setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    );

    expect(
      plan.mealAt(
        monday,
        MealSlot.breakfast,
      )?.id,
      recipe.id,
    );

    expect(
      plan.plannedCount(monday),
      1,
    );

    expect(
      plan.weeklyCount(monday),
      1,
    );
  });

  // PRUEBA 07

  test('Retirar una comida de la planificación', () {
    final plan = createPlan()
        .setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    )
        .setMeal(
      monday,
      MealSlot.breakfast,
      null,
    );

    expect(
      plan.mealAt(
        monday,
        MealSlot.breakfast,
      ),
      isNull,
    );

    expect(
      plan.weeklyCount(monday),
      0,
    );
  });

  // PRUEBA 08

  test('No se permite eliminar una receta utilizada', () {
    final plan = createPlan().setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    );

    expect(
          () => plan.removeRecipe(recipe.id),
      throwsStateError,
    );
  });

  // PRUEBA 09

  test('Los ingredientes repetidos se agrupan', () {
    final plan = createPlan()
        .setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    )
        .setMeal(
      nutritionAddDays(monday, 1),
      MealSlot.breakfast,
      recipe.id,
    );

    final shopping = plan.shoppingForWeek(
      monday,
    );

    expect(shopping.length, 3);

    final oats = shopping.firstWhere(
          (item) => item.key == 'avena',
    );

    expect(oats.occurrences, 2);
  });

  // PRUEBA 10

  test('La lista de compras separa las semanas', () {
    final plan = createPlan().setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    );

    expect(
      plan.shoppingForWeek(monday),
      isNotEmpty,
    );

    expect(
      plan.shoppingForWeek(
        nutritionAddDays(monday, 7),
      ),
      isEmpty,
    );
  });

  // PRUEBA 11

  test('Marcar y reiniciar ingredientes comprados', () {
    final plan = createPlan()
        .setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    )
        .setPurchased(
      monday,
      'avena',
      true,
    );

    final purchased = plan
        .shoppingForWeek(monday)
        .firstWhere(
          (item) => item.key == 'avena',
    );

    expect(purchased.purchased, isTrue);

    final updated = plan.resetShopping(
      monday,
    );

    expect(
      updated
          .shoppingForWeek(monday)
          .where((item) => item.purchased),
      isEmpty,
    );
  });

  // PRUEBA 12

  test('Guardar y recuperar toda la planificación', () {
    final original = createPlan()
        .toggleFavorite(recipe.id)
        .setMeal(
      monday,
      MealSlot.breakfast,
      recipe.id,
    )
        .setPurchased(
      monday,
      'avena',
      true,
    );

    final encoded = jsonEncode(
      original.toMap(),
    );

    final restored = NutritionPlan.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(encoded) as Map,
      ),
    );

    expect(
      restored.recipes.single.name,
      recipe.name,
    );

    expect(
      restored.recipes.single.favorite,
      isTrue,
    );

    expect(
      restored.weeklyCount(monday),
      1,
    );

    expect(
      restored
          .shoppingForWeek(monday)
          .firstWhere(
            (item) => item.key == 'avena',
      )
          .purchased,
      isTrue,
    );
  });
}