import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/src/core/models/food_preferences.dart';
import 'package:snapchef/src/core/models/ingredient.dart';
import 'package:snapchef/src/features/ingredients/application/recommendation_engine.dart';
import 'package:snapchef/src/features/ingredients/data/recommendation_repository.dart';

import 'fakes.dart';

List<Ingredient> _have(List<String> names) => [
  for (final name in names) Ingredient.named(name),
];

List<String> _titles(Recommendations results) => [
  for (final match in results.matches) match.recipe.title,
];

void main() {
  group('ranking', () {
    test('fewest missing first, then most matched, then title', () {
      final results = recommend(
        recipes: [
          testRecipe('Zucchini bake', ['zucchini', 'cheese']), // 1 missing
          testRecipe('Big salad', ['tomato', 'cucumber', 'feta']), // 1 missing
          testRecipe('Tomato toast', ['tomato', 'bread']), // 0 missing
          testRecipe('Apple bake', ['zucchini', 'apple']), // 1 missing
          testRecipe('Feast', ['tomato', 'a', 'b', 'c']), // 3 missing
        ],
        have: _have(['tomato', 'bread', 'cucumber', 'zucchini']),
      );

      expect(_titles(results), [
        'Tomato toast',
        'Big salad', // 2 matched beats the 1-matched ties
        'Apple bake',
        'Zucchini bake',
        'Feast',
      ]);
      expect(results.matches.first.missingCount, 0);
      expect(results.matches[1].matchedCount, 2);
      expect(results.matches[1].missing, ['feta']);
    });

    test('recipes missing their main ingredient come last', () {
      final results = recommend(
        recipes: [
          // 2 missing, but the main ingredient (potatoes) is one of them.
          testRecipe('Potato pancakes', ['potatoes', 'onion', 'egg', 'flour']),
          // 3 missing, main ingredient on the list.
          testRecipe('Shakshuka', [
            'eggs',
            'tomatoes',
            'onion',
            'cumin',
            'paprika',
            'pepper flakes',
          ]),
          // Staples are skipped when finding the main ingredient.
          testRecipe('Miso soup', ['water', 'miso', 'tofu', 'b', 'c']),
        ],
        have: _have(['eggs', 'tomatoes', 'onion', 'miso']),
      );

      expect(_titles(results), ['Shakshuka', 'Miso soup', 'Potato pancakes']);
      expect(results.matches.last.hasMainIngredient, isFalse);
    });

    test('a recipe needs at least one of the ingredients', () {
      final results = recommend(
        recipes: [
          testRecipe('Plain rice', ['rice']),
          testRecipe('Salted water', ['water', 'salt']),
        ],
        have: _have(['egg']),
      );

      expect(results.matches, isEmpty);
      expect(results.hiddenByPreferences, 0);
    });

    test('nothing to rank gives no matches', () {
      expect(recommend(recipes: [], have: _have(['egg'])).matches, isEmpty);
      expect(
        recommend(
          recipes: [
            testRecipe('Eggs', ['egg']),
          ],
          have: [],
        ).matches,
        isEmpty,
      );
    });

    test('names match however they were typed or detected', () {
      final results = recommend(
        recipes: [
          testRecipe('Tomato eggs', ['tomato', 'eggs', 'Green Onions']),
        ],
        have: _have(['Tomatoes', ' EGG ', 'green onion']),
      );

      expect(results.matches.single.missingCount, 0);
      expect(results.matches.single.matchedCount, 3);
    });

    test('an ingredient listed twice in a recipe counts once', () {
      final match = recommend(
        recipes: [
          testRecipe('Butter cake', ['butter', 'flour', 'Butter']),
        ],
        have: _have(['butter']),
      ).matches.single;

      expect(match.matchedCount, 1);
      expect(match.missing, ['flour']);
    });
  });

  group('pantry staples', () {
    final recipe = testRecipe('Fried egg', ['egg', 'olive oil', 'salt']);

    test('are not missing when assumed', () {
      final match = recommend(recipes: [recipe], have: _have(['egg'])).matches;

      expect(match.single.missingCount, 0);
      expect(match.single.statuses, [
        IngredientStatus.have,
        IngredientStatus.staple,
        IngredientStatus.staple,
      ]);
    });

    test('are missing when not assumed', () {
      final match = recommend(
        recipes: [recipe],
        have: _have(['egg']),
        assumeStaples: false,
      ).matches.single;

      expect(match.missing, ['olive oil', 'salt']);
    });

    test('count as matches only when on the list', () {
      final toast = testRecipe('Toast', ['bread', 'salt']);

      expect(
        recommend(recipes: [toast], have: _have(['egg'])).matches,
        isEmpty,
      );
      expect(
        recommend(
          recipes: [toast],
          have: _have(['salt']),
        ).matches.single.matchedCount,
        1,
      );
    });
  });

  group('preferences', () {
    final recipes = [
      testRecipe(
        'Pancakes',
        ['egg', 'milk', 'flour'],
        mealType: 'Breakfast',
        cuisine: 'American',
        allergens: ['Eggs', 'Milk', 'Wheat'],
        dietaryTags: ['Vegetarian'],
      ),
      testRecipe(
        'Egg curry',
        ['egg', 'onion'],
        mealType: 'Dinner',
        cuisine: 'Indian',
        allergens: ['Eggs'],
        dietaryTags: ['Vegetarian', 'Gluten-free'],
      ),
      testRecipe(
        'Dal',
        ['lentils', 'onion'],
        mealType: 'Dinner',
        cuisine: 'Indian',
        dietaryTags: ['Vegan', 'Gluten-free'],
      ),
      testRecipe(
        'Fish curry',
        ['fish', 'onion'],
        mealType: 'Dinner',
        cuisine: 'Indian',
        allergens: ['Fish'],
      ),
    ];
    final have = _have(['egg', 'onion', 'lentils', 'fish', 'milk', 'flour']);

    List<String> titlesFor(FoodPreferences preferences) => _titles(
      recommend(recipes: recipes, have: have, preferences: preferences),
    );

    test('no preferences filter nothing', () {
      expect(titlesFor(const FoodPreferences()), hasLength(4));
    });

    test('meal types and cuisines narrow the results', () {
      expect(titlesFor(const FoodPreferences(mealTypes: {'Breakfast'})), [
        'Pancakes',
      ]);
      expect(
        titlesFor(const FoodPreferences(cuisines: {'Indian'})),
        containsAll(['Egg curry', 'Dal', 'Fish curry']),
      );
    });

    test('declared allergens are left out', () {
      expect(titlesFor(const FoodPreferences(allergens: {'Eggs'})), [
        'Dal',
        'Fish curry',
      ]);
    });

    test('diets need a matching tag; vegan counts as vegetarian', () {
      expect(
        titlesFor(const FoodPreferences(dietary: {'Vegetarian'})),
        containsAll(['Pancakes', 'Egg curry', 'Dal']),
      );
      expect(titlesFor(const FoodPreferences(dietary: {'Vegan'})), ['Dal']);
    });

    test('diets recipes are never tagged with do not filter', () {
      expect(
        titlesFor(const FoodPreferences(dietary: {'Omnivore'})),
        hasLength(4),
      );
    });

    test('says how many recipes preferences hid', () {
      final results = recommend(
        recipes: recipes,
        have: have,
        preferences: const FoodPreferences(allergens: {'Eggs', 'Fish'}),
      );

      expect(_titles(results), ['Dal']);
      expect(results.hiddenByPreferences, 3);
      expect(results.preferencesApplied, isTrue);
    });

    test('unloaded preferences filter nothing and say so', () {
      final results = recommend(recipes: recipes, have: have);

      expect(results.matches, hasLength(4));
      expect(results.preferencesApplied, isFalse);
    });
  });

  group('allergen conflicts', () {
    test('include undeclared allergens named in ingredients', () {
      final recipe = testRecipe('Mayo', ['egg yolks', 'Dijon mustard']);

      expect(
        allergenConflicts(
          recipe,
          const FoodPreferences(allergens: {'Eggs'}, otherAllergens: 'mustard'),
        ),
        unorderedEquals(['Eggs', 'mustard']),
      );
    });

    test('match whole words only', () {
      final recipe = testRecipe('Ratatouille', ['eggplant', 'buttermilk']);

      expect(
        allergenConflicts(
          recipe,
          const FoodPreferences(allergens: {'Eggs', 'Milk'}),
        ),
        isEmpty,
      );
    });

    test('other allergens are comma separated', () {
      final recipe = testRecipe('Celery soup', ['celery', 'onion']);

      expect(
        allergenConflicts(
          recipe,
          const FoodPreferences(otherAllergens: ' lupin, Celery ,'),
        ),
        ['Celery'],
      );
    });
  });

  group('recipe rows', () {
    test('read from the recipes table', () {
      final recipe = RecipeCandidate.fromRow({
        'id': 'r1',
        'title': 'Hummus',
        'meal_type': 'Snack',
        'cuisine': 'Middle Eastern',
        'ingredients': [
          {'name': 'chickpeas', 'quantity': 400, 'unit': 'g'},
          {'name': 'lemon', 'quantity': 0.5, 'unit': 'piece'},
        ],
        'steps': ['Blend.'],
        'allergens': ['Sesame'],
        'dietary_tags': ['Vegan'],
        'author_first_name': 'SnapChef',
        'photo_path': null,
      });

      expect(recipe.title, 'Hummus');
      expect(recipe.ingredients.map((line) => line.label), [
        '400 g chickpeas',
        '0.5 lemon',
      ]);
      expect(recipe.allergens, ['Sesame']);
      expect(recipe.photoPath, isNull);
    });
  });
}
