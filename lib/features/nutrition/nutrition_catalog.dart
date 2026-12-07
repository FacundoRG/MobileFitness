import 'nutrition_legacy_models.dart';

class NutritionCatalog {
  NutritionCatalog._();

  static const recipes = <NutritionRecipe>[
    // ==========================================
    // DESAYUNOS
    // ==========================================

    NutritionRecipe(
      id: 'banana_oatmeal',
      name: 'Avena con banana',
      description: 'Un desayuno cÃ¡lido con fruta y canela.',
      category: MealCategory.breakfast,
      minutes: 15,
      servings: 1,
      allergens: ['Leche si se utiliza', 'Avena'],
      ingredients: [
        RecipeIngredient(name: 'Avena', amount: '1/2 taza'),
        RecipeIngredient(name: 'Banana', amount: '1 unidad'),
        RecipeIngredient(name: 'Leche o agua', amount: '1 taza'),
        RecipeIngredient(name: 'Canela', amount: 'Al gusto'),
      ],
      instructions: [
        'Coloca la avena y la leche o agua en una olla.',
        'Cocina a fuego medio durante 5 a 8 minutos.',
        'Remueve hasta conseguir la consistencia deseada.',
        'AÃ±ade la banana cortada y un poco de canela.',
        'Sirve cuando tenga una temperatura adecuada.',
      ],
    ),

    NutritionRecipe(
      id: 'egg_toast',
      name: 'Tostadas con huevo y tomate',
      description: 'Una combinaciÃ³n sencilla para comenzar el dÃ­a.',
      category: MealCategory.breakfast,
      minutes: 15,
      servings: 1,
      allergens: ['Huevo', 'Trigo'],
      ingredients: [
        RecipeIngredient(name: 'Pan integral', amount: '2 rebanadas'),
        RecipeIngredient(name: 'Huevo', amount: '2 unidades'),
        RecipeIngredient(name: 'Tomate', amount: '1 unidad'),
        RecipeIngredient(name: 'Aceite', amount: '1 cucharadita'),
      ],
      instructions: [
        'Lava y corta el tomate.',
        'Tuesta el pan.',
        'Cocina los huevos completamente.',
        'Coloca el huevo y el tomate sobre las tostadas.',
        'Sirve reciÃ©n preparado.',
      ],
    ),

    NutritionRecipe(
      id: 'yogurt_fruit',
      name: 'Yogur con frutas y avena',
      description: 'Un desayuno fresco y fÃ¡cil de preparar.',
      category: MealCategory.breakfast,
      minutes: 10,
      servings: 1,
      allergens: ['Leche', 'Avena'],
      ingredients: [
        RecipeIngredient(name: 'Yogur natural', amount: '1 taza'),
        RecipeIngredient(name: 'Manzana', amount: '1 unidad'),
        RecipeIngredient(name: 'Avena', amount: '2 cucharadas'),
      ],
      instructions: [
        'Lava y corta la manzana.',
        'Coloca el yogur en un recipiente.',
        'AÃ±ade la fruta y la avena.',
        'Mezcla y disfruta.',
      ],
    ),

    // ==========================================
    // ALMUERZOS
    // ==========================================
    NutritionRecipe(
      id: 'quinoa_salad',
      name: 'Ensalada de quinua',
      description: 'Quinua acompaÃ±ada de verduras frescas y palta.',
      category: MealCategory.lunch,
      minutes: 30,
      servings: 2,
      ingredients: [
        RecipeIngredient(name: 'Quinua', amount: '1 taza'),
        RecipeIngredient(name: 'Tomate', amount: '1 unidad'),
        RecipeIngredient(name: 'Palta', amount: '1 unidad'),
        RecipeIngredient(name: 'Pepino', amount: '1 unidad'),
        RecipeIngredient(name: 'LimÃ³n', amount: '1 unidad'),
      ],
      instructions: [
        'Lava bien la quinua.',
        'CocÃ­nala siguiendo las indicaciones del envase.',
        'Lava y corta las verduras.',
        'Mezcla la quinua cocida con las verduras y la palta.',
        'AÃ±ade jugo de limÃ³n y condimenta al gusto.',
      ],
    ),

    NutritionRecipe(
      id: 'chicken_rice',
      name: 'Pollo con arroz y verduras',
      description: 'Un almuerzo casero con ingredientes sencillos.',
      category: MealCategory.lunch,
      minutes: 40,
      servings: 2,
      difficulty: 'Intermedia',
      ingredients: [
        RecipeIngredient(name: 'Pechuga de pollo', amount: '300 g'),
        RecipeIngredient(name: 'Arroz', amount: '1 taza'),
        RecipeIngredient(name: 'Zanahoria', amount: '1 unidad'),
        RecipeIngredient(name: 'BrÃ³coli', amount: '1 taza'),
        RecipeIngredient(name: 'Aceite', amount: '1 cucharada'),
      ],
      instructions: [
        'Cocina el arroz siguiendo las indicaciones del envase.',
        'Lava y corta las verduras.',
        'Cocina el pollo hasta alcanzar 74 Â°C en su interior.',
        'Saltea las verduras o cocÃ­nalas al vapor.',
        'Sirve el pollo acompaÃ±ado de arroz y verduras.',
      ],
    ),

    NutritionRecipe(
      id: 'lentils',
      name: 'Guiso de lentejas',
      description: 'Una preparaciÃ³n tradicional con legumbres.',
      category: MealCategory.lunch,
      minutes: 45,
      servings: 3,
      ingredients: [
        RecipeIngredient(name: 'Lentejas', amount: '1 taza'),
        RecipeIngredient(name: 'Papa', amount: '2 unidades'),
        RecipeIngredient(name: 'Zanahoria', amount: '1 unidad'),
        RecipeIngredient(name: 'Cebolla', amount: '1 unidad'),
        RecipeIngredient(name: 'Tomate', amount: '1 unidad'),
      ],
      instructions: [
        'Revisa y lava las lentejas.',
        'Corta las verduras en trozos pequeÃ±os.',
        'Coloca los ingredientes en una olla con agua.',
        'Cocina hasta que las lentejas y las verduras estÃ©n tiernas.',
        'Condimenta al gusto y sirve.',
      ],
    ),

    // ==========================================
    // CENAS
    // ==========================================
    NutritionRecipe(
      id: 'vegetable_soup',
      name: 'Sopa de verduras',
      description: 'Una preparaciÃ³n reconfortante y casera.',
      category: MealCategory.dinner,
      minutes: 35,
      servings: 2,
      ingredients: [
        RecipeIngredient(name: 'Papa', amount: '2 unidades'),
        RecipeIngredient(name: 'Zanahoria', amount: '1 unidad'),
        RecipeIngredient(name: 'Zapallo', amount: '250 g'),
        RecipeIngredient(name: 'Cebolla', amount: '1 unidad'),
      ],
      instructions: [
        'Lava, pela y corta las verduras.',
        'ColÃ³calas en una olla con agua.',
        'Cocina hasta que estÃ©n tiernas.',
        'Condimenta segÃºn tus preferencias.',
        'Sirve a una temperatura adecuada.',
      ],
    ),

    NutritionRecipe(
      id: 'vegetable_omelette',
      name: 'Tortilla de verduras',
      description: 'Huevos acompaÃ±ados de verduras frescas.',
      category: MealCategory.dinner,
      minutes: 20,
      servings: 1,
      allergens: ['Huevo'],
      ingredients: [
        RecipeIngredient(name: 'Huevo', amount: '2 unidades'),
        RecipeIngredient(name: 'Espinaca', amount: '1 taza'),
        RecipeIngredient(name: 'Tomate', amount: '1 unidad'),
        RecipeIngredient(name: 'Aceite', amount: '1 cucharadita'),
      ],
      instructions: [
        'Lava y corta las verduras.',
        'Bate los huevos en un recipiente.',
        'Saltea las verduras brevemente.',
        'AÃ±ade los huevos batidos.',
        'Cocina la tortilla hasta que el huevo estÃ© completamente cuajado.',
      ],
    ),

    NutritionRecipe(
      id: 'chickpea_salad',
      name: 'Ensalada de garbanzos',
      description: 'Una combinaciÃ³n fresca de legumbres y verduras.',
      category: MealCategory.dinner,
      minutes: 15,
      servings: 2,
      ingredients: [
        RecipeIngredient(name: 'Garbanzos cocidos', amount: '2 tazas'),
        RecipeIngredient(name: 'Tomate', amount: '1 unidad'),
        RecipeIngredient(name: 'Pepino', amount: '1 unidad'),
        RecipeIngredient(name: 'LimÃ³n', amount: '1 unidad'),
      ],
      instructions: [
        'Escurre los garbanzos previamente cocidos.',
        'Lava y corta las verduras.',
        'Mezcla todos los ingredientes.',
        'AÃ±ade jugo de limÃ³n al gusto.',
        'MantÃ©n refrigerado si no vas a consumirlo inmediatamente.',
      ],
    ),

    // ==========================================
    // LICUADOS
    // ==========================================
    NutritionRecipe(
      id: 'banana_smoothie',
      name: 'Licuado de banana y avena',
      description: 'Una bebida cremosa con ingredientes cotidianos.',
      category: MealCategory.smoothie,
      minutes: 5,
      servings: 1,
      allergens: ['Leche', 'Avena'],
      ingredients: [
        RecipeIngredient(name: 'Banana', amount: '1 unidad'),
        RecipeIngredient(name: 'Leche', amount: '1 taza'),
        RecipeIngredient(name: 'Avena', amount: '2 cucharadas'),
      ],
      instructions: [
        'Pela y corta la banana.',
        'Coloca todos los ingredientes en la licuadora.',
        'LicÃºa hasta obtener una mezcla homogÃ©nea.',
        'Sirve inmediatamente.',
      ],
    ),

    NutritionRecipe(
      id: 'papaya_smoothie',
      name: 'Licuado de papaya',
      description: 'Una bebida fresca con fruta natural.',
      category: MealCategory.smoothie,
      minutes: 5,
      servings: 1,
      ingredients: [
        RecipeIngredient(name: 'Papaya', amount: '1 taza'),
        RecipeIngredient(name: 'Agua potable', amount: '1 taza'),
        RecipeIngredient(name: 'LimÃ³n', amount: 'Al gusto'),
      ],
      instructions: [
        'Lava y pela la papaya.',
        'Retira las semillas y corta la fruta.',
        'LicÃºa con agua potable.',
        'AÃ±ade unas gotas de limÃ³n si lo deseas.',
      ],
    ),

    NutritionRecipe(
      id: 'strawberry_smoothie',
      name: 'Licuado de frutilla y yogur',
      description: 'Una combinaciÃ³n cremosa y refrescante.',
      category: MealCategory.smoothie,
      minutes: 5,
      servings: 1,
      allergens: ['Leche'],
      ingredients: [
        RecipeIngredient(name: 'Frutilla', amount: '1 taza'),
        RecipeIngredient(name: 'Yogur natural', amount: '1 taza'),
      ],
      instructions: [
        'Lava las frutillas.',
        'Retira las hojas.',
        'LicÃºa las frutillas junto con el yogur.',
        'Sirve reciÃ©n preparado.',
      ],
    ),

    // ==========================================
    // MERIENDAS
    // ==========================================
    NutritionRecipe(
      id: 'fruit_salad',
      name: 'Ensalada de frutas',
      description: 'Una mezcla colorida de frutas frescas.',
      category: MealCategory.snack,
      minutes: 10,
      servings: 2,
      ingredients: [
        RecipeIngredient(name: 'Manzana', amount: '1 unidad'),
        RecipeIngredient(name: 'Banana', amount: '1 unidad'),
        RecipeIngredient(name: 'Papaya', amount: '1 taza'),
        RecipeIngredient(name: 'Naranja', amount: '1 unidad'),
      ],
      instructions: [
        'Lava las frutas.',
        'Pela las que lo necesiten.',
        'Corta en trozos del tamaÃ±o deseado.',
        'Mezcla y sirve.',
      ],
    ),

    NutritionRecipe(
      id: 'avocado_toast',
      name: 'Tostada con palta',
      description: 'Una merienda sencilla y rÃ¡pida.',
      category: MealCategory.snack,
      minutes: 10,
      servings: 1,
      allergens: ['Trigo'],
      ingredients: [
        RecipeIngredient(name: 'Pan integral', amount: '2 rebanadas'),
        RecipeIngredient(name: 'Palta', amount: '1/2 unidad'),
        RecipeIngredient(name: 'LimÃ³n', amount: 'Al gusto'),
      ],
      instructions: [
        'Tuesta las rebanadas de pan.',
        'Tritura la palta con un tenedor.',
        'AÃ±ade unas gotas de limÃ³n.',
        'Distribuye la mezcla sobre el pan.',
      ],
    ),

    NutritionRecipe(
      id: 'apple_yogurt',
      name: 'Manzana con yogur y canela',
      description: 'Una merienda fresca con un toque de canela.',
      category: MealCategory.snack,
      minutes: 5,
      servings: 1,
      allergens: ['Leche'],
      ingredients: [
        RecipeIngredient(name: 'Manzana', amount: '1 unidad'),
        RecipeIngredient(name: 'Yogur natural', amount: '1/2 taza'),
        RecipeIngredient(name: 'Canela', amount: 'Al gusto'),
      ],
      instructions: [
        'Lava y corta la manzana.',
        'Coloca el yogur en un recipiente.',
        'AÃ±ade la fruta.',
        'Espolvorea canela al gusto.',
      ],
    ),
  ];

  static NutritionRecipe? find(String id) {
    for (final recipe in recipes) {
      if (recipe.id == id) {
        return recipe;
      }
    }

    return null;
  }
}

