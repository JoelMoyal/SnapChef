// Local design review with sample data. Never connects to Supabase.
// Run: flutter run -t tool/design_preview.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapchef/src/app.dart';
import 'package:snapchef/src/features/accounts/application/auth_providers.dart';
import 'package:snapchef/src/features/accounts/application/profile_providers.dart';
import 'package:snapchef/src/features/accounts/data/auth_repository.dart';
import 'package:snapchef/src/features/accounts/data/profile_repository.dart';
import 'package:snapchef/src/features/ingredients/application/ingredient_providers.dart';
import 'package:snapchef/src/features/ingredients/application/recommendation_providers.dart';
import 'package:snapchef/src/features/ingredients/data/ingredient_list_store.dart';
import 'package:snapchef/src/features/ingredients/data/ingredient_repository.dart';
import 'package:snapchef/src/features/ingredients/data/recommendation_repository.dart';
import 'package:snapchef/src/features/recipes/application/recipe_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = StubAuthRepository(latency: Duration.zero);
  final user = await auth.signUp(
    firstName: 'Demo',
    lastName: 'Chef',
    email: 'demo@example.test',
    password: 'local-preview',
  );
  final kitchen = MemoryIngredientListStore()
    ..lists[user!.id] = ['Tomatoes', 'Eggs', 'Spinach', 'Rice'];
  final recipes = PreviewRecipes(user.id);
  await recipes.loadPhotos();
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        profileRepositoryProvider.overrideWithValue(StubProfileRepository()),
        ingredientListStoreProvider.overrideWithValue(kitchen),
        ingredientRepositoryProvider.overrideWithValue(
          StubIngredientRepository(),
        ),
        recommendationRepositoryProvider.overrideWithValue(recipes),
        recipeRepositoryProvider.overrideWithValue(recipes),
        recipePhotoCreditProvider.overrideWith(
          (ref, path) => previewPhotoCredits[path],
        ),
      ],
      child: const SnapChefApp(),
    ),
  );
}

/// In-memory fixtures for reviewing the real screens without live account data.
class PreviewRecipes implements RecipeDataSource, RecommendationRepository {
  PreviewRecipes(this.owner) {
    rows.addAll([
      _recipe(
        'tomato-eggs',
        'Tomato and egg stir-fry',
        'Dinner',
        'Chinese',
        [
          ('tomatoes', 3, 'piece'),
          ('eggs', 3, 'piece'),
          ('vegetable oil', 2, 'tbsp'),
          ('salt', 0.5, 'tsp'),
        ],
        [
          'Beat the eggs with a pinch of salt. Cut the tomatoes into wedges.',
          'Warm the oil in a pan. Add the eggs and gently stir until just set. Transfer to a plate.',
          'Cook the tomatoes until softened, then return the eggs to the pan and gently toss.',
        ],
        ['Eggs'],
      ),
      _recipe(
        'spinach-rice',
        'Spinach rice',
        'Lunch',
        'Mediterranean',
        [
          ('rice', 1, 'cup'),
          ('spinach', 100, 'g'),
          ('olive oil', 1, 'tbsp'),
          ('salt', 0.5, 'tsp'),
        ],
        [
          'Rinse the rice and cook according to the packet.',
          'Warm the oil in a pan, wilt the spinach, then fold into the rice and season.',
        ],
        [],
      ),
      _recipe(
        'omelette',
        'Spinach and cheese omelette',
        'Breakfast',
        'French',
        [
          ('eggs', 2, 'piece'),
          ('spinach', 50, 'g'),
          ('cheese', 30, 'g'),
          ('olive oil', 1, 'tsp'),
        ],
        [
          'Beat the eggs. Wilt the spinach in a warm oiled pan.',
          'Pour in the eggs. When almost set, add the cheese and fold.',
        ],
        ['Eggs', 'Milk'],
      ),
    ]);
  }
  final String owner;
  final rows = <Map<String, dynamic>>[];
  final bookmarks = <String>{};
  final photos = <String, Uint8List>{};

  /// Preview-only photographs use the same byte download path as uploads.
  /// They are illustrative photos of these dishes, not photos of our recipes.
  Future<void> loadPhotos() async {
    for (final (id, filename) in [
      ('tomato-eggs', 'tomato-eggs'),
      ('spinach-rice', 'spinach-rice'),
      ('omelette', 'spinach-omelette'),
    ]) {
      final data = await rootBundle.load('assets/demo/$filename.jpg');
      photos[id] = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      rows.firstWhere((row) => row['id'] == id)['photo_path'] = id;
    }
  }

  Map<String, dynamic> _recipe(
    String id,
    String title,
    String meal,
    String cuisine,
    List<(String, num, String)> ingredients,
    List<String> steps,
    List<String> allergens,
  ) => {
    'id': id,
    'owner_id': 'sample-author',
    'title': title,
    'author_first_name': 'SnapChef',
    'meal_type': meal,
    'cuisine': cuisine,
    'visibility': 'published',
    'allergens': allergens,
    'allergens_declared': true,
    'dietary_tags': <String>[],
    'steps': steps,
    'ingredients': [
      for (final (name, amount, unit) in ingredients)
        {'name': name, 'quantity': amount, 'unit': unit},
    ],
  };

  List<Map<String, dynamic>> _page(
    Iterable<Map<String, dynamic>> source,
    String? meal,
    String? cuisine,
    String? search,
    int offset,
  ) => source
      .where((r) => meal == null || r['meal_type'] == meal)
      .where((r) => cuisine == null || r['cuisine'] == cuisine)
      .where(
        (r) =>
            search == null ||
            (r['title'] as String).toLowerCase().contains(search.toLowerCase()),
      )
      .skip(offset)
      .take(recipePageSize)
      .toList();

  @override
  Future<List<RecipeCandidate>> publishedRecipes() async => [
    for (final r in rows.where((r) => r['visibility'] == 'published'))
      RecipeCandidate.fromRow(r),
  ];
  @override
  Future<List<Map<String, dynamic>>> options() async => [
    for (final meal in ['Breakfast', 'Lunch', 'Dinner', 'Snack', 'Dessert'])
      {'kind': 'meal', 'value': meal},
    for (final cuisine in ['Chinese', 'French', 'Italian', 'Mediterranean'])
      {'kind': 'cuisine', 'value': cuisine},
    for (final unit in ['piece', 'g', 'cup', 'tbsp', 'tsp'])
      {'kind': 'unit', 'value': unit},
    for (final allergen in ['Eggs', 'Milk', 'Wheat', 'Peanuts'])
      {'kind': 'allergen', 'value': allergen},
  ];
  @override
  Future<List<Map<String, dynamic>>> catalog({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => _page(
    rows.where((r) => r['owner_id'] == 'sample-author'),
    mealType,
    cuisine,
    search,
    offset,
  );
  @override
  Future<List<Map<String, dynamic>>> community({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => _page(
    rows.where(
      (r) => r['owner_id'] != 'sample-author' && r['visibility'] == 'published',
    ),
    mealType,
    cuisine,
    search,
    offset,
  );
  @override
  Future<List<Map<String, dynamic>>> mine({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => _page(
    rows.where((r) => r['owner_id'] == owner),
    mealType,
    cuisine,
    search,
    offset,
  );
  @override
  Future<List<Map<String, dynamic>>> saved({
    String? mealType,
    String? cuisine,
    String? search,
    int offset = 0,
  }) async => [
    for (final row in _page(
      rows.where((r) => bookmarks.contains(r['id'])),
      mealType,
      cuisine,
      search,
      offset,
    ))
      {'recipes': row},
  ];
  @override
  Future<Map<String, dynamic>> get(String id) async =>
      rows.firstWhere((r) => r['id'] == id);
  @override
  Future<bool> isSaved(String id) async => bookmarks.contains(id);
  @override
  Future<void> save(String id) async {
    bookmarks.add(id);
  }

  @override
  Future<void> unsave(String id) async {
    bookmarks.remove(id);
  }

  @override
  Future<void> delete(String id) async {
    rows.removeWhere((r) => r['id'] == id);
    bookmarks.remove(id);
  }

  @override
  Future<Map<String, dynamic>> create(RecipeDraft draft) async {
    final row = {
      'id': 'local-${DateTime.now().microsecondsSinceEpoch}',
      'owner_id': owner,
      ...draft.toJson(),
    };
    rows.insert(0, row);
    return row;
  }

  @override
  Future<Map<String, dynamic>> update(String id, RecipeDraft draft) async {
    final row = await get(id);
    row.addAll(draft.toJson());
    return row;
  }

  @override
  Future<void> uploadPhoto(
    String id,
    Uint8List bytes, {
    required String contentType,
  }) async {
    photos[id] = bytes;
    (await get(id))['photo_path'] = id;
  }

  @override
  Future<Uint8List> downloadPhoto(String path) async => photos[path]!;
}

const previewPhotoCredits = <String, String>{
  'tomato-eggs': 'Illustrative photo: Hunan cuisine, stir-fried tomato with eggs\nHuangdan2060 · CC BY 3.0\nhttps://commons.wikimedia.org/wiki/File:Hunan_cuisine,_stir-fried_tomato_with_eggs.jpg\nhttps://creativecommons.org/licenses/by/3.0/\nDisplayed with a center crop.',
  'spinach-rice': 'Illustrative photo: Spanakorizo (Las Siete Orillas project) (2)\nEl Mono Español · CC BY-SA 4.0\nhttps://commons.wikimedia.org/wiki/File:Σπανακόρυζο_Spanakorizo_(Las_Siete_Orillas_project)_(2).jpg\nhttps://creativecommons.org/licenses/by-sa/4.0/\nDisplayed with a center crop under the same license.',
  'omelette': 'Illustrative photo: Egg and spinach breakfast omelet 2\nKurt Kaiser · CC0 1.0\nhttps://commons.wikimedia.org/wiki/File:Egg_and_spinach_breakfast_omelet_2.jpg\nhttps://creativecommons.org/publicdomain/zero/1.0/\nDisplayed with a center crop.',
};
