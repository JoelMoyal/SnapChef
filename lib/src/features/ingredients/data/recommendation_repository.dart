import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One ingredient line of a recipe, e.g. 400 g chickpeas.
class RecipeLine {
  const RecipeLine({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  final String name;
  final num quantity;
  final String unit;

  /// "400 g chickpeas", "2 eggs", "0.5 tsp salt".
  String get label {
    final amount = quantity == quantity.roundToDouble()
        ? quantity.round().toString()
        : quantity.toString();
    return unit == 'piece' ? '$amount $name' : '$amount $unit $name';
  }
}

/// A published recipe that recommendations rank. Read from the `recipes`
/// table created by `supabase/migrations/202611170001_recipes.sql`.
class RecipeCandidate {
  const RecipeCandidate({
    required this.id,
    required this.title,
    required this.mealType,
    required this.cuisine,
    required this.ingredients,
    required this.steps,
    this.allergens = const [],
    this.dietaryTags = const [],
    this.authorFirstName = '',
    this.photoPath,
  });

  factory RecipeCandidate.fromRow(Map<String, dynamic> row) => RecipeCandidate(
    id: row['id'] as String,
    title: row['title'] as String,
    mealType: row['meal_type'] as String,
    cuisine: row['cuisine'] as String,
    ingredients: [
      for (final line in row['ingredients'] as List)
        RecipeLine(
          name: line['name'] as String,
          quantity: line['quantity'] as num,
          unit: line['unit'] as String,
        ),
    ],
    steps: List<String>.from(row['steps'] as List),
    allergens: List<String>.from(row['allergens'] as List? ?? const []),
    dietaryTags: List<String>.from(row['dietary_tags'] as List? ?? const []),
    authorFirstName: row['author_first_name'] as String? ?? '',
    photoPath: row['photo_path'] as String?,
  );

  final String id;
  final String title;
  final String mealType;
  final String cuisine;
  final List<RecipeLine> ingredients;
  final List<String> steps;

  /// Allergens the author declared, from the shared allergen list.
  final List<String> allergens;

  /// Diets the author says the recipe suits, e.g. "Vegan".
  final List<String> dietaryTags;
  final String authorFirstName;
  final String? photoPath;
}

/// Thrown when recipes can't be loaded; [message] is shown to the user as-is.
class RecommendationException implements Exception {
  const RecommendationException(this.message);

  final String message;

  @override
  String toString() => 'RecommendationException($message)';
}

/// Where recommendations get the recipes they rank.
abstract interface class RecommendationRepository {
  /// Every published recipe the signed-in user can read: the SnapChef
  /// catalog and community recipes, including their own published ones.
  Future<List<RecipeCandidate>> publishedRecipes();
}

/// Reads published recipes from Supabase. Ranking happens in the app so
/// recipe names match the way the ingredient list combines them ("Tomatoes"
/// and "tomato" are the same ingredient).
class SupabaseRecommendationRepository implements RecommendationRepository {
  SupabaseRecommendationRepository(this._client);

  final SupabaseClient _client;

  /// Upper bound on recipes ranked per visit. Far above the MVP catalog;
  /// move ranking into the database if published recipes outgrow it.
  static const limit = 1000;

  @override
  Future<List<RecipeCandidate>> publishedRecipes() async {
    if (_client.auth.currentUser == null) {
      throw const RecommendationException('Please log in again.');
    }
    try {
      final rows = await _client
          .from('recipes')
          .select(
            'id, title, meal_type, cuisine, ingredients, steps, allergens, '
            'dietary_tags, author_first_name, photo_path',
          )
          .eq('visibility', 'published')
          .order('published_at', ascending: false)
          .order('id')
          .limit(limit);
      return [for (final row in rows) RecipeCandidate.fromRow(row)];
    } on PostgrestException catch (error) {
      if (error.code == '42P01' || error.code == 'PGRST205') {
        debugPrint(
          'The recipes table is missing. Apply the recipe migrations '
          '(see docs/SETUP.md).',
        );
        throw const RecommendationException(
          'Recipes aren’t available yet. Please try again later.',
        );
      }
      throw const RecommendationException(
        'Couldn’t load recipes. Please try again.',
      );
    } on TypeError {
      throw const RecommendationException(
        'Couldn’t read the recipes. Please try again.',
      );
    } catch (_) {
      throw const RecommendationException(
        'Unable to connect. Check your internet connection and try again.',
      );
    }
  }
}
