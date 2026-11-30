import '../../../core/models/food_preferences.dart';
import '../../../core/models/ingredient.dart';
import '../data/recommendation_repository.dart';

/// Whether the user can cover one recipe ingredient.
enum IngredientStatus {
  /// On the user's confirmed list.
  have,

  /// Not on the list, but a pantry staple the user said they keep.
  staple,

  /// Needs buying.
  missing,
}

/// Ingredients most kitchens keep. With "assume pantry staples" on, a recipe
/// doesn't count them as missing.
const pantryStaples = [
  'water',
  'salt',
  'pepper',
  'black pepper',
  'oil',
  'olive oil',
  'vegetable oil',
];

final _stapleKeys = {for (final name in pantryStaples) Ingredient.keyFor(name)};

/// A recipe scored against the user's ingredients.
class RecipeMatch {
  RecipeMatch(this.recipe, this.statuses)
    : assert(statuses.length == recipe.ingredients.length);

  final RecipeCandidate recipe;

  /// One status per line of [RecipeCandidate.ingredients], in order.
  final List<IngredientStatus> statuses;

  /// Distinct recipe ingredients the user has. A name listed twice in a
  /// recipe counts once.
  int get matchedCount => _distinct(IngredientStatus.have).length;

  /// Distinct recipe ingredients the user still needs.
  int get missingCount => missing.length;

  /// Names of the ingredients to buy, in recipe order, without repeats.
  List<String> get missing => _distinct(IngredientStatus.missing);

  /// Whether the user has the recipe's main ingredient: the first one that
  /// isn't a pantry staple. Recipes list it first ("potatoes" for potato
  /// pancakes). True when the recipe is all staples.
  bool get hasMainIngredient {
    for (final (i, line) in recipe.ingredients.indexed) {
      if (_stapleKeys.contains(Ingredient.keyFor(line.name))) continue;
      return statuses[i] == IngredientStatus.have;
    }
    return true;
  }

  List<String> _distinct(IngredientStatus status) {
    final seen = <String>{};
    return [
      for (final (i, line) in recipe.ingredients.indexed)
        if (statuses[i] == status && seen.add(Ingredient.keyFor(line.name)))
          line.name,
    ];
  }
}

/// Ranked recipes for one ingredient list.
class Recommendations {
  const Recommendations({
    required this.matches,
    required this.hiddenByPreferences,
    required this.preferencesApplied,
  });

  /// Best first: recipes with their main ingredient on the list, then fewest
  /// missing ingredients, then most matched.
  final List<RecipeMatch> matches;

  /// Recipes that use the user's ingredients but were left out for their
  /// meal types, cuisines, diet or allergens.
  final int hiddenByPreferences;

  /// False when preferences couldn't be loaded, so nothing was filtered out.
  final bool preferencesApplied;
}

/// Ranks [recipes] by how well [have] covers them.
///
/// A recipe needs at least one ingredient from [have]. Recipes that don't fit
/// [preferences] are left out; pass null when they couldn't be loaded. Names
/// are compared with [Ingredient.keyFor], so "Tomatoes" covers "tomato".
/// Order is deterministic: main ingredient on the list, fewest missing, most
/// matched, then title.
Recommendations recommend({
  required Iterable<RecipeCandidate> recipes,
  required Iterable<Ingredient> have,
  FoodPreferences? preferences,
  bool assumeStaples = true,
}) {
  final haveKeys = _keys(have);
  final matches = <RecipeMatch>[];
  var hidden = 0;
  for (final recipe in recipes) {
    final match = _match(recipe, haveKeys, assumeStaples);
    if (match.matchedCount == 0) continue;
    if (preferences != null && !suits(recipe, preferences)) {
      hidden++;
      continue;
    }
    matches.add(match);
  }
  matches.sort(_bestFirst);
  return Recommendations(
    matches: matches,
    hiddenByPreferences: hidden,
    preferencesApplied: preferences != null,
  );
}

/// Marks each ingredient of one [recipe] as had, a staple or missing.
RecipeMatch matchRecipe(
  RecipeCandidate recipe,
  Iterable<Ingredient> have, {
  bool assumeStaples = true,
}) => _match(recipe, _keys(have), assumeStaples);

Set<String> _keys(Iterable<Ingredient> have) =>
    {for (final ingredient in have) Ingredient.keyFor(ingredient.name)}
      ..remove('');

RecipeMatch _match(
  RecipeCandidate recipe,
  Set<String> haveKeys,
  bool assumeStaples,
) => RecipeMatch(recipe, [
  for (final line in recipe.ingredients)
    _status(Ingredient.keyFor(line.name), haveKeys, assumeStaples),
]);

IngredientStatus _status(String key, Set<String> have, bool assumeStaples) {
  if (have.contains(key)) return IngredientStatus.have;
  final staple = assumeStaples && _stapleKeys.contains(key);
  return staple ? IngredientStatus.staple : IngredientStatus.missing;
}

int _bestFirst(RecipeMatch a, RecipeMatch b) {
  if (a.hasMainIngredient != b.hasMainIngredient) {
    return a.hasMainIngredient ? -1 : 1;
  }
  var order = a.missingCount.compareTo(b.missingCount);
  if (order != 0) return order;
  order = b.matchedCount.compareTo(a.matchedCount);
  if (order != 0) return order;
  order = a.recipe.title.toLowerCase().compareTo(b.recipe.title.toLowerCase());
  if (order != 0) return order;
  return a.recipe.id.compareTo(b.recipe.id);
}

/// Whether [recipe] fits the user's meal types, cuisines, diet and allergens.
/// Empty meal type or cuisine selections mean "any".
bool suits(RecipeCandidate recipe, FoodPreferences preferences) {
  if (preferences.mealTypes.isNotEmpty &&
      !preferences.mealTypes.contains(recipe.mealType)) {
    return false;
  }
  if (preferences.cuisines.isNotEmpty &&
      !preferences.cuisines.contains(recipe.cuisine)) {
    return false;
  }
  for (final diet in preferences.dietary) {
    if (!_meetsDiet(recipe.dietaryTags, diet)) return false;
  }
  return allergenConflicts(recipe, preferences).isEmpty;
}

/// Recipes are only tagged with [FoodPreferences.dietaryOptions]; any other
/// saved diet can't be checked, so it doesn't filter. Vegan recipes are also
/// vegetarian.
bool _meetsDiet(List<String> tags, String diet) {
  if (!FoodPreferences.dietaryOptions.contains(diet)) return true;
  if (tags.contains(diet)) return true;
  return diet == 'Vegetarian' && tags.contains('Vegan');
}

/// Allergens the user avoids that [recipe] may contain: ones the author
/// declared, plus any of the user's allergens or "other allergens" that
/// appear as a whole word in an ingredient name ("Eggs" flags "egg yolks",
/// "mustard" flags "dijon mustard"). Returned in the user's wording.
///
/// This is a safety net, not a guarantee: "Tree nuts" doesn't flag "almonds".
List<String> allergenConflicts(
  RecipeCandidate recipe,
  FoodPreferences preferences,
) {
  final conflicts = <String>{
    for (final allergen in recipe.allergens)
      if (preferences.allergens.contains(allergen)) allergen,
  };
  final avoided = [
    ...preferences.allergens,
    for (final name in preferences.otherAllergens.split(','))
      if (name.trim().isNotEmpty) name.trim(),
  ];
  final names = [
    for (final line in recipe.ingredients) ' ${_words(line.name)} ',
  ];
  for (final allergen in avoided) {
    final words = _words(allergen);
    if (words.isEmpty) continue;
    if (names.any((name) => name.contains(' $words '))) conflicts.add(allergen);
  }
  return conflicts.toList();
}

/// [name] as lowercase words with each word's plural folded, so whole-word
/// checks work regardless of plurals: "Egg Yolks" → "egg yolk".
String _words(String name) => name
    .split(RegExp(r'\s+'))
    .map(Ingredient.keyFor)
    .where((word) => word.isNotEmpty)
    .join(' ');
