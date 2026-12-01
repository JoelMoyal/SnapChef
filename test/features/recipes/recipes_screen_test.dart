import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/src/core/models/app_user.dart';
import 'package:snapchef/src/core/models/food_preferences.dart';
import 'package:snapchef/src/features/accounts/application/auth_providers.dart';
import 'package:snapchef/src/features/accounts/application/profile_providers.dart';
import 'package:snapchef/src/features/accounts/data/profile_repository.dart';
import 'package:snapchef/src/features/ingredients/application/ingredient_providers.dart';
import 'package:snapchef/src/features/ingredients/data/ingredient_list_store.dart';
import 'package:snapchef/src/features/recipes/application/recipe_providers.dart';
import 'package:snapchef/src/features/recipes/presentation/recipes_screen.dart';

Map<String, dynamic> _recipe(
  String id,
  String title, {
  String owner = 'user-a',
  String visibility = 'published',
  String meal = 'Dinner',
  List<String> allergens = const [],
}) => {
  'id': id,
  'owner_id': owner,
  'title': title,
  'author_first_name': 'Alex',
  'meal_type': meal,
  'cuisine': 'Italian',
  'visibility': visibility,
  'ingredients': [
    {'name': 'tomato', 'quantity': 2, 'unit': 'piece'},
  ],
  'steps': ['Cook the tomatoes.'],
  'allergens': allergens,
  'allergens_declared': true,
  'dietary_tags': <String>[],
};

final _private = _recipe(
  'recipe-a',
  'Private tomato supper',
  visibility: 'private',
);

/// Filters like the database would, and records what was asked for.
class _Recipes extends Fake implements RecipeDataSource {
  _Recipes({
    List<Map<String, dynamic>> catalog = const [],
    List<Map<String, dynamic>> community = const [],
  }) : catalogRows = catalog,
       communityRows = community;

  final List<Map<String, dynamic>> catalogRows;
  final List<Map<String, dynamic>> communityRows;
  final offsets = <int>[];
  ({String? meal, String? cuisine, String? search})? lastFilters;
  int saves = 0;
  final deleted = <String>[];

  List<Map<String, dynamic>> _page(
    List<Map<String, dynamic>> rows,
    String? meal,
    String? cuisine,
    String? search,
    int offset,
  ) {
    lastFilters = (meal: meal, cuisine: cuisine, search: search);
    offsets.add(offset);
    return rows
        .where((r) => meal == null || r['meal_type'] == meal)
        .where((r) => cuisine == null || r['cuisine'] == cuisine)
        .where(
          (r) =>
              search == null ||
              (r['title'] as String).toLowerCase().contains(
                search.toLowerCase(),
              ),
        )
        .skip(offset)
        .take(recipePageSize)
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> options() async => [
    {'kind': 'meal', 'value': 'Breakfast'},
    {'kind': 'meal', 'value': 'Dinner'},
    {'kind': 'cuisine', 'value': 'Italian'},
    {'kind': 'unit', 'value': 'piece'},
    {'kind': 'allergen', 'value': 'Milk'},
  ];
  @override
  Future<List<Map<String, dynamic>>> mine({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => _page([_private], mealType, cuisine, search, offset);
  @override
  Future<List<Map<String, dynamic>>> community({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => _page(communityRows, mealType, cuisine, search, offset);
  @override
  Future<List<Map<String, dynamic>>> catalog({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => _page(catalogRows, mealType, cuisine, search, offset);
  @override
  Future<List<Map<String, dynamic>>> saved({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => [];
  @override
  Future<Map<String, dynamic>> get(String id) async => [
    _private,
    ...catalogRows,
    ...communityRows,
  ].firstWhere((r) => r['id'] == id);
  @override
  Future<bool> isSaved(String id) async => false;
  @override
  Future<Map<String, dynamic>> create(RecipeDraft draft) async {
    saves++;
    return _private;
  }

  @override
  Future<void> delete(String id) async => deleted.add(id);
}

Future<void> _pump(
  WidgetTester tester,
  _Recipes repo, {
  String userId = 'user-a',
  List<String> kitchen = const [],
  FoodPreferences preferences = const FoodPreferences(),
}) async {
  tester.view
    ..physicalSize = const Size(1179, 2556)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = MemoryIngredientListStore()..lists[userId] = kitchen;
  final profile = StubProfileRepository();
  await profile.savePreferences(preferences);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recipeRepositoryProvider.overrideWithValue(repo),
        profileRepositoryProvider.overrideWithValue(profile),
        ingredientListStoreProvider.overrideWithValue(store),
        authStateProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(
              id: userId,
              email: 'test@example.com',
              firstName: 'Alex',
              lastName: 'Tester',
            ),
          ),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: RecipesScreen())),
    ),
  );
  await tester.pumpAndSettle();
  await _openList(tester, 'Mine');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openList(WidgetTester tester, String label) async {
  final personal = label == 'Mine' || label == 'Saved';
  await _tap(tester, find.text(personal ? 'My recipes' : 'Browse'));
  final target = switch (label) {
    'Mine' => 'Created by me',
    'Catalog' => 'SnapChef recipes',
    _ => label,
  };
  await _tap(tester, find.byTooltip('Choose recipe collection'));
  await _tap(
    tester,
    find.widgetWithText(CheckedPopupMenuItem<RecipeList>, target),
  );
}

void main() {
  testWidgets('opens private recipe details and shows owner actions', (
    tester,
  ) async {
    await _pump(tester, _Recipes());
    await _tap(tester, find.text('Private tomato supper'));
    expect(find.text('2 tomato'), findsOneWidget);
    expect(find.text('Private: only you can see it.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Edit recipe'), 250);
    expect(find.text('Edit recipe'), findsOneWidget);
    expect(find.text('Delete recipe'), findsOneWidget);
    expect(find.text('Save recipe'), findsNothing);
  });

  testWidgets('does not render edit/delete actions for another owner', (
    tester,
  ) async {
    // The fake intentionally supplies a foreign private row to exercise the UI
    // ownership guard independently; real database RLS excludes this row.
    await _pump(tester, _Recipes(), userId: 'user-b');
    await _tap(tester, find.text('Private tomato supper'));
    expect(find.text('Edit recipe'), findsNothing);
    expect(find.text('Delete recipe'), findsNothing);
  });

  testWidgets('deleting a recipe asks first', (tester) async {
    final repo = _Recipes();
    await _pump(tester, repo);
    await _tap(tester, find.text('Private tomato supper'));

    await _tap(tester, find.text('Delete recipe'));
    expect(find.text('Delete recipe?'), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(repo.deleted, isEmpty);

    await _tap(tester, find.text('Delete recipe'));
    await _tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(repo.deleted, ['recipe-a']);
    expect(find.text('Recipe deleted'), findsOneWidget);
  });

  testWidgets('a recipe from the Recipes tab is compared with the kitchen', (
    tester,
  ) async {
    await _pump(
      tester,
      _Recipes(catalog: [_recipe('c1', 'Tomato soup')]),
      kitchen: ['Tomato'],
    );
    await _openList(tester, 'Catalog');
    await _tap(tester, find.text('Tomato soup'));

    // The same page as Recipe ideas: coverage, marks and Save.
    expect(find.text('You have everything you need'), findsOneWidget);
    expect(find.text('You have'), findsOneWidget);
    expect(find.text('Save recipe'), findsOneWidget);
  });

  testWidgets('switches lists with the segmented control', (tester) async {
    await _pump(
      tester,
      _Recipes(
        catalog: [_recipe('c1', 'Catalog pasta')],
        community: [_recipe('m1', 'Community curry', owner: 'user-b')],
      ),
    );
    expect(find.text('Private tomato supper'), findsOneWidget);
    expect(find.text('Private'), findsOneWidget);

    await _openList(tester, 'Community');
    expect(find.text('Community curry'), findsOneWidget);
    expect(find.text('Private tomato supper'), findsNothing);
    // No "Published" label on recipes that are all published anyway.
    expect(find.textContaining('Published'), findsNothing);
    expect(find.text('Dinner · Italian · by Alex'), findsOneWidget);

    await _openList(tester, 'Catalog');
    expect(find.text('Catalog pasta'), findsOneWidget);
  });

  testWidgets('search and filters narrow every list', (tester) async {
    final repo = _Recipes(
      catalog: [
        _recipe('c1', 'Pancakes', meal: 'Breakfast'),
        _recipe('c2', 'Pasta'),
      ],
    );
    await _pump(tester, repo);
    await _openList(tester, 'Catalog');

    await tester.enterText(find.byType(TextField), 'pan');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(repo.lastFilters?.search, 'pan');
    expect(find.text('Pancakes'), findsOneWidget);
    expect(find.text('Pasta'), findsNothing);

    await _tap(tester, find.byTooltip('Filter recipes'));
    await _tap(tester, find.text('Any meal'));
    await _tap(tester, find.text('Dinner').last);
    await _tap(tester, find.text('Apply filters'));
    expect(repo.lastFilters, (meal: 'Dinner', cuisine: null, search: 'pan'));
    expect(find.text('No recipes match'), findsOneWidget);

    await _tap(tester, find.text('Clear search and filters'));
    expect(find.text('Pancakes'), findsOneWidget);
    expect(find.text('Pasta'), findsOneWidget);
  });

  testWidgets('dismissing filters leaves the current results unchanged', (
    tester,
  ) async {
    final repo = _Recipes(catalog: [_recipe('c1', 'Pasta')]);
    await _pump(tester, repo);
    await _openList(tester, 'Catalog');
    await _tap(tester, find.byTooltip('Filter recipes'));
    await _tap(tester, find.text('Any meal'));
    await _tap(tester, find.text('Breakfast').last);
    Navigator.of(tester.element(find.text('Filter recipes'))).pop();
    await tester.pumpAndSettle();
    expect(repo.lastFilters?.meal, isNull);
    expect(find.text('Pasta'), findsOneWidget);
    expect(find.text('Clear filters'), findsNothing);
  });

  testWidgets('resetting filters preserves the search query', (tester) async {
    final repo = _Recipes(catalog: [_recipe('c1', 'Pasta')]);
    await _pump(tester, repo);
    await _openList(tester, 'Catalog');
    await tester.enterText(find.byType(TextField), 'pasta');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await _tap(tester, find.byTooltip('Filter recipes'));
    await _tap(tester, find.text('Any meal'));
    await _tap(tester, find.text('Breakfast').last);
    await _tap(tester, find.text('Apply filters'));
    expect(find.text('No recipes match'), findsOneWidget);
    await _tap(tester, find.byTooltip('Filter recipes'));
    await _tap(tester, find.text('Reset filters'));
    await _tap(tester, find.text('Apply filters'));
    expect(repo.lastFilters, (meal: null, cuisine: null, search: 'pasta'));
    expect(find.text('Pasta'), findsOneWidget);
  });

  testWidgets('scrolling to the end loads the next page', (tester) async {
    final repo = _Recipes(
      catalog: [for (var i = 0; i < 35; i++) _recipe('c$i', 'Recipe $i')],
    );
    await _pump(tester, repo);
    await _openList(tester, 'Catalog');
    expect(find.text('Page 1'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Recipe 34'),
      500,
      scrollable: find.byType(Scrollable).last,
    );

    expect(find.text('Recipe 34'), findsOneWidget);
    expect(repo.offsets, containsAllInOrder([0, 30]));
  });

  testWidgets('cards warn about allergens the user avoids', (tester) async {
    await _pump(
      tester,
      _Recipes(
        catalog: [
          _recipe('c1', 'Cheese pasta', allergens: ['Milk']),
        ],
      ),
      preferences: const FoodPreferences(allergens: {'Milk'}),
    );
    await _openList(tester, 'Catalog');

    expect(find.text('Contains Milk'), findsOneWidget);
  });

  testWidgets('an empty list explains what goes there', (tester) async {
    await _pump(tester, _Recipes());
    await _openList(tester, 'Saved');

    expect(find.text('Nothing saved yet'), findsOneWidget);
  });

  testWidgets('rejects an incomplete recipe without writing to storage', (
    tester,
  ) async {
    final repo = _Recipes();
    await _pump(tester, repo);
    await _tap(tester, find.text('New'));
    await tester.scrollUntilVisible(
      find.text('Save recipe'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save recipe'));
    await tester.pumpAndSettle();
    expect(repo.saves, 0);
    await tester.scrollUntilVisible(
      find.text('Confirm your allergen declaration.'),
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Confirm your allergen declaration.'), findsOneWidget);
  });

  testWidgets('the editor waits for Save before showing errors', (
    tester,
  ) async {
    await _pump(tester, _Recipes());
    await _tap(tester, find.text('New'));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Recipe title'),
      'Soup',
    );
    await tester.pumpAndSettle();

    expect(find.text('Required'), findsNothing);
    expect(find.text('Confirm your allergen declaration.'), findsNothing);
  });

  testWidgets('leaving the editor with changes asks first', (tester) async {
    await _pump(tester, _Recipes());
    await _tap(tester, find.text('New'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Recipe title'),
      'Soup',
    );
    await tester.pumpAndSettle();

    await _tap(tester, find.byType(BackButton));
    expect(find.text('Discard changes?'), findsOneWidget);
    await _tap(tester, find.text('Keep editing'));
    expect(find.text('Soup'), findsOneWidget);

    await _tap(tester, find.byType(BackButton));
    await _tap(tester, find.text('Discard'));
    expect(find.text('Create recipe'), findsNothing);
    expect(find.text('Private tomato supper'), findsOneWidget);
  });

  testWidgets('leaving an untouched editor does not ask', (tester) async {
    await _pump(tester, _Recipes());
    await _tap(tester, find.text('New'));

    await _tap(tester, find.byType(BackButton));

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Private tomato supper'), findsOneWidget);
  });
}
