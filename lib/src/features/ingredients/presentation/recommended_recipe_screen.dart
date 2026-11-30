import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/adaptive.dart';
import '../../../theme.dart';
import '../../recipes/application/recipe_providers.dart';
import '../application/recommendation_engine.dart';
import '../application/recommendation_providers.dart';

/// A recommended recipe with each ingredient marked as one the user has,
/// a pantry staple, or missing. Missing ones can be copied as a shopping
/// list, and the recipe can be saved to the Recipes tab.
class RecommendedRecipeScreen extends ConsumerWidget {
  const RecommendedRecipeScreen({super.key, required this.match});

  final RecipeMatch match;

  Future<void> _copyShoppingList(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: match.missing.join('\n')));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Shopping list copied')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recipe = match.recipe;
    final preferences = ref.watch(recommendationPreferencesProvider);
    final conflicts = preferences.valueOrNull == null
        ? const <String>[]
        : allergenConflicts(recipe, preferences.valueOrNull!);
    final total = match.matchedCount + match.missingCount;
    final photo = recipe.photoPath;

    return Scaffold(
      appBar: AppBar(title: const Text('Recipe')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (photo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ref
                  .watch(recipePhotoProvider(photo))
                  .when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (bytes) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        bytes,
                        height: 220,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
            ),
          Text(recipe.title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            [
              recipe.mealType,
              recipe.cuisine,
              if (recipe.authorFirstName.isNotEmpty)
                'by ${recipe.authorFirstName}',
            ].join(' · '),
          ),
          const SizedBox(height: 16),
          Text(
            match.missingCount == 0
                ? 'You have everything you need'
                : 'You have ${match.matchedCount} of $total ingredients',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: total == 0 ? 1 : match.matchedCount / total,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 16),
          if (conflicts.isNotEmpty)
            Text(
              'Allergen warning: ${conflicts.join(', ')}',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          Text(
            'Declared allergens: '
            '${recipe.allergens.isEmpty ? 'None' : recipe.allergens.join(', ')}',
          ),
          if (preferences.hasError || preferences.valueOrNull == null)
            const Text(
              'Your allergen preferences aren’t loaded. Check the '
              'ingredients carefully.',
            ),
          const SizedBox(height: 20),
          Text('Ingredients', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (final (i, line) in recipe.ingredients.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    _IngredientRow(
                      label: line.label,
                      status: match.statuses[i],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (match.missingCount > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _copyShoppingList(context),
                icon: Icon(
                  adaptiveIcon(
                    context,
                    Icons.copy_outlined,
                    CupertinoIcons.doc_on_doc,
                  ),
                ),
                label: const Text('Copy shopping list'),
              ),
            ),
          const SizedBox(height: 20),
          Text('Steps', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final (i, step) in recipe.steps.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    child: Text('${i + 1}', style: theme.textTheme.labelMedium),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(step)),
                ],
              ),
            ),
          const SizedBox(height: 20),
          _SaveButton(recipeId: recipe.id),
          const SizedBox(height: 12),
          Text(
            'Always check ingredients and cross-contact information.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({required this.label, required this.status});

  final String label;
  final IngredientStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ios = useCupertino(context);
    final (icon, color, note) = switch (status) {
      IngredientStatus.have => (
        ios ? CupertinoIcons.checkmark_circle_fill : Icons.check_circle,
        BrandColors.orangeText,
        'You have',
      ),
      IngredientStatus.staple => (
        ios ? CupertinoIcons.cube_box : Icons.kitchen_outlined,
        colors.onSurfaceVariant,
        'Pantry',
      ),
      IngredientStatus.missing => (
        ios ? CupertinoIcons.cart_badge_plus : Icons.add_shopping_cart,
        colors.error,
        'Missing',
      ),
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(icon, color: color),
      title: Text(label),
      trailing: Text(note, style: TextStyle(color: color)),
    );
  }
}

/// Bookmarks the recipe in the Recipes tab's Saved list.
class _SaveButton extends ConsumerStatefulWidget {
  const _SaveButton({required this.recipeId});

  final String recipeId;

  @override
  ConsumerState<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<_SaveButton> {
  bool _busy = false;

  Future<void> _toggle(bool saved) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final recipes = ref.read(recipeRepositoryProvider);
      if (saved) {
        await recipes.unsave(widget.recipeId);
      } else {
        await recipes.save(widget.recipeId);
      }
      ref.invalidate(recipeSavedProvider(widget.recipeId));
      ref.invalidate(recipeListProvider);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              saved ? 'Removed from Saved' : 'Saved to Recipes › Saved',
            ),
          ),
        );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(recipeError(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(recipeSavedProvider(widget.recipeId));
    if (saved.hasError) {
      return OutlinedButton(
        onPressed: () => ref.invalidate(recipeSavedProvider(widget.recipeId)),
        child: const Text('Retry loading saved status'),
      );
    }
    final isSaved = saved.valueOrNull ?? false;
    return FilledButton.tonalIcon(
      onPressed: _busy || !saved.hasValue ? null : () => _toggle(isSaved),
      icon: Icon(
        useCupertino(context)
            ? (isSaved ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark)
            : (isSaved ? Icons.bookmark : Icons.bookmark_add_outlined),
      ),
      label: Text(isSaved ? 'Saved' : 'Save recipe'),
    );
  }
}
