import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/adaptive.dart';
import '../../../theme.dart';
import '../../ingredients/application/recommendation_engine.dart';
import '../../ingredients/application/recommendation_providers.dart';
import '../../ingredients/data/recommendation_repository.dart';
import '../application/recipe_providers.dart';

/// One recipe, laid out the same way wherever it is opened (Recipe ideas or
/// the Recipes tab): photo, title, Save, how much of it the user has,
/// ingredients marked have / pantry / missing, then numbered steps.
class RecipePage extends ConsumerWidget {
  const RecipePage({
    super.key,
    required this.recipe,
    this.match,
    this.canSave = true,
    this.note,
    this.actions = const [],
  });

  final RecipeCandidate recipe;

  /// How the user's ingredients cover the recipe. Null when there is nothing
  /// to compare with, which shows a plain ingredient list.
  final RecipeMatch? match;

  /// Only published recipes can be saved.
  final bool canSave;

  /// A short line under the title, such as who can see the recipe.
  final String? note;

  /// Extra buttons at the end, such as Edit and Delete for the owner.
  final List<Widget> actions;

  Future<void> _copyShoppingList(
    BuildContext context,
    RecipeMatch match,
  ) async {
    await Clipboard.setData(ClipboardData(text: match.missing.join('\n')));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Shopping list copied')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final match = this.match;
    final preferences = ref.watch(recommendationPreferencesProvider);
    final conflicts = preferences.valueOrNull == null
        ? const <String>[]
        : allergenConflicts(recipe, preferences.valueOrNull!);
    final photo = recipe.photoPath;

    return Scaffold(
      appBar: AppBar(title: const Text('Recipe')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (photo != null && photo.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: RecipeCover(path: photo),
              ),
            ),
          Text(recipe.title, style: theme.textTheme.headlineLarge),
          const SizedBox(height: 4),
          Text(
            [
              recipe.mealType,
              recipe.cuisine,
              if (recipe.authorFirstName.isNotEmpty)
                'by ${recipe.authorFirstName}',
            ].join(' · '),
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note!, style: theme.textTheme.bodySmall),
          ],
          if (canSave) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: _SaveButton(recipeId: recipe.id),
            ),
          ],
          if (match != null) ...[
            const SizedBox(height: 20),
            _Coverage(match: match),
          ],
          const SizedBox(height: 16),
          if (conflicts.isNotEmpty)
            _AllergenWarning(conflicts: conflicts)
          else if (preferences.hasError || preferences.valueOrNull == null)
            Text(
              'Your allergen preferences aren’t loaded. Check the '
              'ingredients carefully.',
              style: TextStyle(color: colors.error),
            ),
          Text(
            'Declared allergens: '
            '${recipe.allergens.isEmpty ? 'None' : recipe.allergens.join(', ')}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          Text('Ingredients', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final (i, line) in recipe.ingredients.indexed) ...[
            _IngredientRow(label: line.label, status: match?.statuses[i]),
            const Divider(height: 1),
          ],
          if (match != null && match.missingCount > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _copyShoppingList(context, match),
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
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: BrandColors.orangeText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(step, style: theme.textTheme.bodyLarge)),
                ],
              ),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 24),
            for (final action in actions)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: action),
          ],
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

/// A plain-language availability summary, separate from allergen information.
class _Coverage extends StatelessWidget {
  const _Coverage({required this.match});

  final RecipeMatch match;

  @override
  Widget build(BuildContext context) {
    final total = match.matchedCount + match.missingCount;
    final ready = match.missingCount == 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          ready ? Icons.check_circle_outline : Icons.shopping_basket_outlined,
          size: 21,
          color: ready ? BrandColors.greenText : BrandColors.orangeText,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            ready
                ? 'You have everything you need'
                : 'You have ${match.matchedCount} of $total ingredients',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: ready ? BrandColors.greenText : null),
          ),
        ),
      ],
    );
  }
}

/// A red box naming the user's allergens that this recipe may contain.
class _AllergenWarning extends StatelessWidget {
  const _AllergenWarning({required this.conflicts});

  final List<String> conflicts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            adaptiveIcon(
              context,
              Icons.warning_amber_rounded,
              CupertinoIcons.exclamationmark_triangle_fill,
            ),
            color: colors.onErrorContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Allergen warning: ${conflicts.join(', ')}',
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// One ingredient line, marked when the user's list was compared with it.
class _IngredientRow extends StatelessWidget {
  const _IngredientRow({required this.label, required this.status});

  final String label;
  final IngredientStatus? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ios = useCupertino(context);
    final (icon, color, note) = switch (status) {
      null => (
        ios ? CupertinoIcons.circle_fill : Icons.circle,
        colors.onSurfaceVariant,
        null,
      ),
      IngredientStatus.have => (
        ios ? CupertinoIcons.checkmark_circle_fill : Icons.check_circle,
        BrandColors.greenText,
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
      titleTextStyle: Theme.of(context).textTheme.bodyLarge,
      leading: Icon(icon, color: color, size: status == null ? 8 : null),
      minLeadingWidth: status == null ? 8 : null,
      title: Text(label),
      subtitle: note == null
          ? null
          : Text(note, style: TextStyle(color: color, fontSize: 13)),
    );
  }
}

/// Bookmarks the recipe in the My recipes collection's Saved list.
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
              saved ? 'Removed from Saved' : 'Saved to Recipes › My recipes',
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
    return TextButton.icon(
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

/// A wide recipe photo. Missing or unreadable photos take no space.
class RecipeCover extends ConsumerWidget {
  const RecipeCover({super.key, this.path, this.showCredit = true});

  final String? path;
  final bool showCredit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    if (path == null || path.trim().isEmpty) return const SizedBox.shrink();
    final credit = ref.watch(recipePhotoCreditProvider(path));
    return ref
        .watch(recipePhotoProvider(path))
        .when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (bytes) => Image.memory(
            bytes,
            width: double.infinity,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (frame == null && !wasSynchronouslyLoaded) {
                return const SizedBox.shrink();
              }
              return AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child,
                    if (credit != null && showCredit)
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: IconButton.filledTonal(
                          tooltip: 'Photo credit',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: BrandColors.ink,
                          ),
                          icon: const Icon(Icons.info_outline, size: 18),
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Photo credit'),
                              content: SingleChildScrollView(
                                child: SelectableText(credit),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
  }
}

/// Real recipe photography only. Missing photos leave a clean text row.
/// The trailing gap belongs to the image so it also disappears on failure.
class RecipeThumbnail extends ConsumerWidget {
  const RecipeThumbnail({super.key, this.path, this.size = 56});

  final String? path;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    if (path == null || path.trim().isEmpty) return const SizedBox.shrink();
    return ref
        .watch(recipePhotoProvider(path))
        .when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (bytes) => Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (frame == null && !wasSynchronouslyLoaded) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(right: 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: child,
                ),
              );
            },
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
  }
}
