import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../../../core/models/food_preferences.dart';
import '../../accounts/application/auth_providers.dart';
import '../../accounts/application/profile_providers.dart';
import '../../accounts/data/profile_repository.dart';
import '../data/recommendation_repository.dart';
import 'ingredient_providers.dart';
import 'recommendation_engine.dart';

/// Where recommendations read recipes. Tests override this with a fake.
final recommendationRepositoryProvider = Provider<RecommendationRepository>(
  (ref) => SupabaseRecommendationRepository(Supabase.instance.client),
);

/// Whether salt, pepper, oil and water count as already in the kitchen.
final assumePantryStaplesProvider = StateProvider<bool>((ref) => true);

/// Published recipes, loaded each time the results screen opens.
final recommendationCatalogProvider =
    FutureProvider.autoDispose<List<RecipeCandidate>>((ref) {
      ref.watch(authStateProvider.select((auth) => auth.valueOrNull?.id));
      return ref.watch(recommendationRepositoryProvider).publishedRecipes();
    });

/// The user's saved food preferences, or null if they couldn't be loaded.
/// Reloaded each time the results screen opens, so edits apply right away.
final recommendationPreferencesProvider =
    FutureProvider.autoDispose<FoodPreferences?>((ref) async {
      ref.watch(authStateProvider.select((auth) => auth.valueOrNull?.id));
      try {
        return await ref.watch(profileRepositoryProvider).loadPreferences();
      } on ProfileException {
        return null;
      }
    });

/// Recipes ranked against the confirmed ingredients. Recomputes when the
/// ingredients, preferences or pantry-staples switch change.
final recommendationsProvider = FutureProvider.autoDispose<Recommendations>((
  ref,
) async {
  final have = ref.watch(confirmedIngredientsProvider);
  final assumeStaples = ref.watch(assumePantryStaplesProvider);
  final recipes = ref.watch(recommendationCatalogProvider.future);
  final preferences = ref.watch(recommendationPreferencesProvider.future);
  return recommend(
    recipes: await recipes,
    have: have,
    preferences: await preferences,
    assumeStaples: assumeStaples,
  );
});
