import 'package:flutter/material.dart';

import '../../recipes/presentation/recipe_page.dart';
import '../application/recommendation_engine.dart';

/// A recommended recipe with each ingredient marked as one the user has,
/// a pantry staple, or missing. Missing ones can be copied as a shopping
/// list, and the recipe can be saved to the Recipes tab. Same page as a
/// recipe opened from the Recipes tab.
class RecommendedRecipeScreen extends StatelessWidget {
  const RecommendedRecipeScreen({super.key, required this.match});

  final RecipeMatch match;

  @override
  Widget build(BuildContext context) =>
      RecipePage(recipe: match.recipe, match: match);
}
