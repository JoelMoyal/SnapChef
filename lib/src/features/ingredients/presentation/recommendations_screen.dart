import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/ingredient.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../theme.dart';
import '../../accounts/presentation/preferences_screen.dart';
import '../../recipes/presentation/recipe_page.dart' show RecipeCover;
import '../application/ingredient_providers.dart';
import '../application/recommendation_engine.dart';
import '../application/recommendation_providers.dart';
import '../data/recommendation_repository.dart';
import 'recommended_recipe_screen.dart';

/// Owner: Joël — recommendations (Phase 4).
///
/// Recipes ranked against the confirmed ingredients: ones whose main
/// ingredient is on the list first, then fewest missing. Recipes that clash with the user's food preferences
/// are left out, and the empty state says when that happened. Recipes the
/// user can cook now come first under "Ready to cook"; the rest keep their
/// order under "With a few extras".
class RecommendationsScreen extends ConsumerWidget {
  const RecommendationsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const RecommendationsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(recommendationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Recipe ideas')),
      body: results.when(
        skipLoadingOnReload: true,
        loading: () =>
            const Center(child: CircularProgressIndicator.adaptive()),
        error: (error, _) => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _Message(
              icon: adaptiveIcon(
                context,
                Icons.cloud_off_outlined,
                CupertinoIcons.cloud,
              ),
              title: 'Couldn’t load recipes',
              body: error is RecommendationException
                  ? error.message
                  : 'Something went wrong. Please try again.',
              actions: [
                FilledButton(
                  onPressed: () => _reload(ref),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (results) => RefreshIndicator.adaptive(
          onRefresh: () async {
            _reload(ref);
            await ref.read(recommendationsProvider.future);
          },
          child: _Results(results: results),
        ),
      ),
    );
  }
}

void _reload(WidgetRef ref) {
  ref.invalidate(recommendationCatalogProvider);
  ref.invalidate(recommendationPreferencesProvider);
}

class _Results extends ConsumerWidget {
  const _Results({required this.results});

  final Recommendations results;

  Future<void> _editPreferences(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(PreferencesScreen.route());
    ref.invalidate(recommendationPreferencesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ingredients = ref.watch(confirmedIngredientsProvider);
    final matches = results.matches;
    final ready = [
      for (final match in matches)
        if (match.missingCount == 0) match,
    ];
    final shopping = [
      for (final match in matches)
        if (match.missingCount > 0) match,
    ];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (matches.isNotEmpty) ...[
          Text('What you can cook', style: theme.textTheme.headlineLarge),
          const SizedBox(height: 4),
        ],
        _IngredientSummary(ingredients: ingredients),
        if (!results.preferencesApplied)
          Card(
            margin: const EdgeInsets.only(top: 12),
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.warning_amber_rounded),
              title: const Text(
                'We couldn’t load your food preferences, so allergen and '
                'diet filters are off. Check every recipe’s ingredients.',
              ),
              trailing: TextButton(
                onPressed: () =>
                    ref.invalidate(recommendationPreferencesProvider),
                child: const Text('Retry'),
              ),
            ),
          ),
        if (ingredients.isEmpty)
          _Message(
            icon: adaptiveIcon(
              context,
              Icons.kitchen_outlined,
              CupertinoIcons.camera,
            ),
            title: 'Add some ingredients first',
            body: 'Snap a photo or type what you have, then tap Find recipes.',
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Add ingredients'),
              ),
            ],
          )
        else if (matches.isEmpty && results.hiddenByPreferences > 0)
          _Message(
            icon: adaptiveIcon(
              context,
              Icons.tune,
              CupertinoIcons.slider_horizontal_3,
            ),
            title: 'Nothing fits your preferences yet',
            body:
                '${_recipes(results.hiddenByPreferences)} use these '
                'ingredients but don’t match your meal types, cuisines, diet '
                'or allergens.',
            actions: [
              FilledButton(
                onPressed: () => _editPreferences(context, ref),
                child: const Text('Adjust preferences'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Edit ingredients'),
              ),
            ],
          )
        else if (matches.isEmpty)
          _Message(
            icon: adaptiveIcon(
              context,
              Icons.search_off,
              CupertinoIcons.search,
            ),
            title: 'No recipes use these ingredients yet',
            body:
                'Add a few more ingredients or check their spelling. You can '
                'also share a recipe of your own in the Recipes tab.',
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Edit ingredients'),
              ),
            ],
          )
        else ...[
          if (ready.isNotEmpty) ...[
            _SectionHeader(title: 'Ready to cook', count: ready.length),
            for (final match in ready) _MatchCard(match: match),
          ],
          if (shopping.isNotEmpty) ...[
            _SectionHeader(title: 'With a few extras', count: shopping.length),
            for (final match in shopping) _MatchCard(match: match),
          ],
          if (results.hiddenByPreferences > 0)
            TextButton(
              onPressed: () => _editPreferences(context, ref),
              child: Text(
                '${_recipes(results.hiddenByPreferences)} hidden by your '
                'food preferences',
              ),
            ),
        ],
        const SizedBox(height: 24),
        const _Pantry(),
        const SizedBox(height: 16),
        Text(
          'Allergen filters use what recipe authors declare and ingredient '
          'names. Always check labels before cooking.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _IngredientSummary extends ConsumerWidget {
  const _IngredientSummary({required this.ingredients});

  final List<Ingredient> ingredients;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final staples = ref.watch(assumePantryStaplesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Using ${ingredients.length} ${ingredients.length == 1 ? 'ingredient' : 'ingredients'}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Edit'),
            ),
          ],
        ),
        if (staples)
          Text(
            'Plus salt, pepper, oil and water',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Secondary settings follow the recipes, keeping food above the fold.
class _Pantry extends ConsumerWidget {
  const _Pantry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final staples = ref.watch(assumePantryStaplesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          shape: const Border(),
          collapsedShape: const Border(),
          title: Text('Pantry staples', style: theme.textTheme.bodyMedium),
          subtitle: Text(
            staples
                ? 'Salt, pepper, oil and water included'
                : 'Only your listed ingredients',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          children: [
            _StaplesSwitch(
              value: staples,
              onChanged: (value) =>
                  ref.read(assumePantryStaplesProvider.notifier).state = value,
            ),
          ],
        ),
        const Divider(),
      ],
    );
  }
}

/// "I have salt, pepper, oil and water", with the native iOS switch on
/// iPhones.
class _StaplesSwitch extends StatelessWidget {
  const _StaplesSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const title = Text('I have salt, pepper, oil and water');
    final subtitle = Text(
      'Don’t count them as missing',
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
    if (!useCupertino(context)) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: title,
        subtitle: subtitle,
        value: value,
        onChanged: onChanged,
      );
    }
    return MergeSemantics(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: title,
        subtitle: subtitle,
        trailing: CupertinoSwitch(value: value, onChanged: onChanged),
        onTap: () => onChanged(!value),
      ),
    );
  }
}

String _recipes(int count) => count == 1 ? '1 recipe' : '$count recipes';

/// "Ready to cook  3".
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
      child: Semantics(
        header: true,
        label: '$title, ${_recipes(count)}',
        excludeSemantics: true,
        child: Row(
          children: [
            Flexible(
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match});

  final RecipeMatch match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recipe = match.recipe;
    final ready = match.missingCount == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: BrandColors.separator),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecommendedRecipeScreen(match: match),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RecipeCover(path: recipe.photoPath, showCredit: false),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recipe.title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      '${recipe.mealType} · ${recipe.cuisine}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      label:
                          'You have ${match.matchedCount} of ${match.matchedCount + match.missingCount} ingredients',
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              ready
                                  ? Icons.check_circle_outline
                                  : Icons.add_circle_outline,
                              size: 18,
                              color: ready
                                  ? BrandColors.greenText
                                  : BrandColors.orangeText,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ready
                                  ? 'You have everything'
                                  : 'Missing: ${match.missing.join(', ')}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: ready
                                    ? BrandColors.greenText
                                    : BrandColors.orangeText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'View recipe',
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        const Icon(Icons.arrow_forward, size: 18),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: BrandColors.orange.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: BrandColors.orangeText),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: actions,
          ),
        ],
      ),
    );
  }
}
