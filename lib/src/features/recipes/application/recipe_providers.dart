import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../recipes/recipe_repository.dart';
import '../../accounts/application/auth_providers.dart';

export '../../../../recipes/recipe_repository.dart'
    show RecipeDraft, RecipeIngredient, RecipeDataSource;

final recipeRepositoryProvider = Provider<RecipeDataSource>((ref) {
  ref.watch(authStateProvider);
  return RecipeRepository(Supabase.instance.client);
});
final recipeOptionsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(recipeRepositoryProvider).options(),
);

/// The four lists on the Recipes tab.
enum RecipeList {
  mine('Mine'),
  saved('Saved'),
  community('Community'),
  catalog('Catalog');

  const RecipeList(this.label);

  final String label;
}

/// Rows per page of a recipe list.
const recipePageSize = 30;

/// One page of one list, narrowed by meal type, cuisine and a title search.
typedef RecipeQuery = ({
  RecipeList list,
  String? meal,
  String? cuisine,
  String? search,
  int page,
});

final recipeListProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, RecipeQuery>((ref, query) async {
      final repo = ref.watch(recipeRepositoryProvider);
      final offset = query.page * recipePageSize;
      final (meal, cuisine, search) = (query.meal, query.cuisine, query.search);
      switch (query.list) {
        case RecipeList.community:
          return repo.community(
            mealType: meal,
            cuisine: cuisine,
            search: search,
            offset: offset,
          );
        case RecipeList.saved:
          final rows = await repo.saved(
            mealType: meal,
            cuisine: cuisine,
            search: search,
            offset: offset,
          );
          return rows
              .map((r) => Map<String, dynamic>.from(r['recipes'] as Map))
              .toList();
        case RecipeList.catalog:
          return repo.catalog(
            mealType: meal,
            cuisine: cuisine,
            search: search,
            offset: offset,
          );
        case RecipeList.mine:
          return repo.mine(
            mealType: meal,
            cuisine: cuisine,
            search: search,
            offset: offset,
          );
      }
    });
final recipeDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>(
      (ref, id) => ref.watch(recipeRepositoryProvider).get(id),
    );
final recipeSavedProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, id) => ref.watch(recipeRepositoryProvider).isSaved(id),
);
final recipePhotoProvider = FutureProvider.autoDispose
    .family<Uint8List, String>(
      (ref, path) => ref.watch(recipeRepositoryProvider).downloadPhoto(path),
    );

/// Optional credit for editorial or preview photography. User uploads have
/// no supplied credit; the preview supplies the source and license together.
final recipePhotoCreditProvider = Provider.family<String?, String>(
  (ref, path) => null,
);

String recipeError(Object error) {
  if (error is PostgrestException &&
      {'42P01', 'PGRST205'}.contains(error.code)) {
    debugPrint(
      'Recipe tables are missing. Apply the recipe migrations '
      '(see docs/SETUP.md).',
    );
    return 'Recipes aren’t available yet. Please try again later.';
  }
  return 'Could not load or save the recipe. Check your connection and try again.';
}
