import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/adaptive.dart';
import '../../../theme.dart';
import '../../accounts/presentation/preferences_screen.dart';
import '../../recipes/presentation/recipes_screen.dart' show RecipeThumbnail;
import '../application/ingredient_providers.dart';
import '../application/recommendation_engine.dart';
import '../application/recommendation_providers.dart';
import '../data/recommendation_repository.dart';
import 'recommended_recipe_screen.dart';

/// Owner: Joël — recommendations (Phase 4).
///
/// Recipes ranked against the confirmed ingredients: ones whose main
/// ingredient is on the list first, then fewest missing. Recipes that clash with the user's food preferences
/// are left out, and the empty state says when that happened.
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
              icon: Icons.cloud_off_outlined,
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
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Cooking with', style: theme.textTheme.titleMedium),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(
                adaptiveIcon(
                  context,
                  Icons.edit_outlined,
                  CupertinoIcons.pencil,
                ),
              ),
              label: const Text('Edit'),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final ingredient in ingredients)
              Chip(
                label: Text(ingredient.name),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        _StaplesSwitch(
          value: ref.watch(assumePantryStaplesProvider),
          onChanged: (value) =>
              ref.read(assumePantryStaplesProvider.notifier).state = value,
        ),
        if (!results.preferencesApplied)
          Card(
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
        const SizedBox(height: 8),
        if (ingredients.isEmpty)
          _Message(
            icon: Icons.kitchen_outlined,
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
            icon: Icons.tune,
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
            icon: Icons.search_off,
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
          Text(
            '${_recipes(matches.length)} · best matches first',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          for (final match in matches) _MatchCard(match: match),
          if (results.hiddenByPreferences > 0)
            TextButton(
              onPressed: () => _editPreferences(context, ref),
              child: Text(
                '${_recipes(results.hiddenByPreferences)} hidden by your '
                'food preferences',
              ),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'Allergen filters use what recipe authors declare and ingredient '
          'names. Always check labels before cooking.',
          style: theme.textTheme.bodySmall,
        ),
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
    const subtitle = Text('Don’t count them as missing');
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

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match});

  final RecipeMatch match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recipe = match.recipe;
    final total = match.matchedCount + match.missingCount;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RecommendedRecipeScreen(match: match),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 48,
                child: Center(child: RecipeThumbnail(path: recipe.photoPath)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recipe.title, style: theme.textTheme.titleMedium),
                    Text(
                      '${recipe.mealType} · ${recipe.cuisine}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    if (match.missingCount == 0)
                      Row(
                        children: [
                          Icon(
                            adaptiveIcon(
                              context,
                              Icons.check_circle,
                              CupertinoIcons.checkmark_circle_fill,
                            ),
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'You have everything',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: BrandColors.orangeText,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      Text(
                        'You have ${match.matchedCount} of $total ingredients',
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        'Missing: ${match.missing.join(', ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                adaptiveIcon(
                  context,
                  Icons.chevron_right,
                  CupertinoIcons.chevron_forward,
                ),
                color: theme.colorScheme.onSurfaceVariant,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            title,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center),
          const SizedBox(height: 16),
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
