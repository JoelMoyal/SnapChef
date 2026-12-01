import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/src/core/models/food_preferences.dart';
import 'package:snapchef/src/core/models/ingredient.dart';
import 'package:snapchef/src/features/accounts/application/profile_providers.dart';
import 'package:snapchef/src/features/accounts/data/profile_repository.dart';
import 'package:snapchef/src/features/ingredients/application/ingredient_providers.dart';
import 'package:snapchef/src/features/ingredients/application/recommendation_providers.dart';
import 'package:snapchef/src/features/ingredients/data/recommendation_repository.dart';
import 'package:snapchef/src/features/ingredients/presentation/recommendations_screen.dart';
import 'package:snapchef/src/features/recipes/application/recipe_providers.dart';

import 'fakes.dart';

class _Bookmarks extends Fake implements RecipeDataSource {
  final bookmarked = <String>{};

  @override
  Future<bool> isSaved(String id) async => bookmarked.contains(id);

  @override
  Future<void> save(String id) async => bookmarked.add(id);

  @override
  Future<void> unsave(String id) async => bookmarked.remove(id);
}

class _FailingProfile implements ProfileRepository {
  @override
  Future<FoodPreferences> loadPreferences() async =>
      throw const ProfileException('Unable to connect.');

  @override
  Future<void> savePreferences(FoodPreferences preferences) async {}
}

final _recipes = [
  testRecipe(
    'Shakshuka',
    ['eggs', 'tomatoes', 'onion', 'olive oil'],
    allergens: ['Eggs'],
  ),
  testRecipe('Tomato rice', ['rice', 'tomato', 'onion', 'salt']),
  testRecipe('Pancakes', ['flour', 'milk', 'eggs', 'butter']),
  testRecipe('Fruit salad', ['apple', 'banana']),
];

late FakeRecommendationRepository recipes;
late _Bookmarks _bookmarks;

Future<void> _pump(
  WidgetTester tester, {
  List<String> have = const ['Egg', 'Tomato', 'Onion'],
  ProfileRepository? profile,
}) async {
  // A phone-width screen tall enough to lay out every card: the test font
  // draws every letter as a wide block, so text wraps a lot.
  tester.view
    ..physicalSize = const Size(1179, 6000)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  recipes = FakeRecommendationRepository(_recipes);
  _bookmarks = _Bookmarks();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recommendationRepositoryProvider.overrideWithValue(recipes),
        profileRepositoryProvider.overrideWithValue(
          profile ?? StubProfileRepository(),
        ),
        recipeRepositoryProvider.overrideWithValue(_bookmarks),
        confirmedIngredientsProvider.overrideWith(
          (ref) => [for (final name in have) Ingredient.named(name)],
        ),
      ],
      child: const MaterialApp(home: RecommendationsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<String> _cardTitles(WidgetTester tester) => [
  for (final recipe in _recipes)
    if (find.text(recipe.title).evaluate().isNotEmpty) recipe.title,
]..sort((a, b) => _y(tester, a).compareTo(_y(tester, b)));

double _y(WidgetTester tester, String title) =>
    tester.getTopLeft(find.text(title)).dy;

void main() {
  testWidgets('ranks recipes that use the ingredients, best first', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Using 3 ingredients'), findsOneWidget);
    expect(find.byType(Chip), findsNothing);
    expect(find.bySemanticsLabel('Ready to cook, 1 recipe'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Missing some ingredients, 2 recipes'),
      findsOneWidget,
    );
    expect(_cardTitles(tester), ['Shakshuka', 'Tomato rice', 'Pancakes']);
    expect(find.text('You have everything'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('You have 2 of 3 ingredients')),
      findsOneWidget,
    );
    expect(find.text('Missing: rice'), findsOneWidget);
    expect(find.text('Missing: flour, milk, butter'), findsOneWidget);
    expect(find.text('Fruit salad'), findsNothing);
  });

  testWidgets('counting pantry staples as missing re-ranks', (tester) async {
    await _pump(tester);

    await _tap(tester, find.text('Pantry staples'));
    await _tap(tester, find.text('I have salt, pepper, oil and water'));

    expect(recipes.loads, 1, reason: 'the switch re-ranks without reloading');
    expect(find.text('You have everything'), findsNothing);
    expect(find.text('Missing: olive oil'), findsOneWidget);
    expect(find.text('Missing: rice, salt'), findsOneWidget);
  });

  testWidgets('says when preferences hid every match', (tester) async {
    final profile = StubProfileRepository();
    await profile.savePreferences(
      const FoodPreferences(allergens: {'Eggs'}, mealTypes: {'Breakfast'}),
    );
    await _pump(tester, profile: profile);

    expect(find.text('Nothing fits your preferences yet'), findsOneWidget);
    expect(
      find.textContaining('3 recipes use these ingredients'),
      findsOneWidget,
    );
    expect(find.text('Adjust preferences'), findsOneWidget);
  });

  testWidgets('says when no recipe uses the ingredients', (tester) async {
    await _pump(tester, have: ['Durian']);

    expect(find.text('No recipes use these ingredients yet'), findsOneWidget);
    expect(find.text('Edit ingredients'), findsOneWidget);
  });

  testWidgets('warns when preferences could not be loaded', (tester) async {
    await _pump(tester, profile: _FailingProfile());

    expect(find.textContaining('filters are off'), findsOneWidget);
    expect(_cardTitles(tester), hasLength(3));
  });

  testWidgets('a failed load can be retried', (tester) async {
    recipes = FakeRecommendationRepository()
      ..error = const RecommendationException('Unable to connect.');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recommendationRepositoryProvider.overrideWithValue(recipes),
          profileRepositoryProvider.overrideWithValue(StubProfileRepository()),
          confirmedIngredientsProvider.overrideWith(
            (ref) => [Ingredient.named('egg')],
          ),
        ],
        child: const MaterialApp(home: RecommendationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Couldn’t load recipes'), findsOneWidget);
    expect(find.text('Unable to connect.'), findsOneWidget);

    recipes
      ..error = null
      ..recipes = _recipes;
    await _tap(tester, find.text('Try again'));

    expect(find.text('Shakshuka'), findsOneWidget);
  });

  testWidgets('details mark each ingredient and copy the shopping list', (
    tester,
  ) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester);

    await _tap(tester, find.text('Pancakes'));

    expect(find.text('You have 1 of 4 ingredients'), findsOneWidget);
    expect(find.text('Declared allergens: None'), findsOneWidget);
    expect(find.text('You have'), findsOneWidget);
    expect(find.text('Missing'), findsNWidgets(3));

    await _tap(tester, find.text('Copy shopping list'));
    expect(clipboard, ['flour\nmilk\nbutter']);
    expect(find.text('Shopping list copied'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Cook everything together.'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Cook everything together.'), findsOneWidget);
  });

  testWidgets('a recommended recipe can be saved', (tester) async {
    await _pump(tester);
    await _tap(tester, find.text('Shakshuka'));

    await _tap(tester, find.text('Save recipe'));

    expect(_bookmarks.bookmarked, {'shakshuka'});
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Saved to Recipes › My recipes'), findsOneWidget);
  });
}
