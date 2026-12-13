import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/ingredient_avatar.dart';
import '../../../core/widgets/surface_card.dart';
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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          if (photo != null && photo.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(BrandShapes.cardRadius),
                  boxShadow: BrandShapes.cardShadow,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(BrandShapes.cardRadius),
                  child: RecipeCover(path: photo, aspectRatio: 4 / 3),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(recipe.title, style: theme.textTheme.headlineLarge),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InfoPill(
                      label: recipe.mealType,
                      icon: adaptiveIcon(
                        context,
                        Icons.schedule,
                        CupertinoIcons.clock,
                      ),
                    ),
                    InfoPill(
                      label: recipe.cuisine,
                      icon: adaptiveIcon(
                        context,
                        Icons.public,
                        CupertinoIcons.globe,
                      ),
                    ),
                    if (recipe.authorFirstName.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          'by ${recipe.authorFirstName}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                if (note != null) ...[
                  const SizedBox(height: 10),
                  Text(note!, style: theme.textTheme.bodySmall),
                ],
                if (canSave) ...[
                  const SizedBox(height: 14),
                  _SaveButton(recipeId: recipe.id),
                ],
              ],
            ),
          ),
          if (match != null) ...[
            const SizedBox(height: 20),
            _Coverage(match: match),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (conflicts.isNotEmpty)
                  _AllergenWarning(conflicts: conflicts)
                else if (preferences.hasError ||
                    preferences.valueOrNull == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Your allergen preferences aren’t loaded. Check the '
                      'ingredients carefully.',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1, right: 6),
                      child: Icon(
                        adaptiveIcon(
                          context,
                          Icons.info_outline,
                          CupertinoIcons.info_circle,
                        ),
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Declared allergens: '
                        '${recipe.allergens.isEmpty ? 'None' : recipe.allergens.join(', ')}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _SectionTitle(
            title: 'Ingredients',
            trailing: '${recipe.ingredients.length}',
          ),
          const SizedBox(height: 10),
          SurfaceCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final (i, line) in recipe.ingredients.indexed) ...[
                    if (i > 0) const Divider(height: 0.5, indent: 68),
                    _IngredientRow(
                      name: line.name,
                      label: line.label,
                      status: match?.statuses[i],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (match != null && match.missingCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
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
            ),
          const SizedBox(height: 28),
          _SectionTitle(title: 'Steps', trailing: '${recipe.steps.length}'),
          const SizedBox(height: 6),
          for (final (i, step) in recipe.steps.indexed)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: BrandColors.orangeSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: BrandColors.orangeText,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        step,
                        semanticsLabel: 'Step ${i + 1}. $step',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 24),
            for (final action in actions)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: action),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Always check ingredients and cross-contact information.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Ingredients  4": a section heading with a quiet count.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Flexible(child: Text(title, style: theme.textTheme.titleLarge)),
            const SizedBox(width: 8),
            ExcludeSemantics(
              child: Text(
                trailing,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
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
    final accent = ready ? BrandColors.greenText : BrandColors.orangeText;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: ready ? BrandColors.greenSoft : BrandColors.orangeSoft,
        borderRadius: BorderRadius.circular(BrandShapes.tileRadius + 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ready ? Icons.check_circle : Icons.shopping_basket_outlined,
                size: 22,
                color: accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ready
                      ? 'You have everything you need'
                      : 'You have ${match.matchedCount} of $total ingredients',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: ready ? BrandColors.greenText : BrandColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: total == 0 ? 1 : match.matchedCount / total,
                minHeight: 6,
                color: ready ? BrandColors.green : BrandColors.orange,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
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
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(BrandShapes.tileRadius),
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
  const _IngredientRow({
    required this.name,
    required this.label,
    required this.status,
  });

  final String name;
  final String label;
  final IngredientStatus? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ios = useCupertino(context);
    final mark = switch (status) {
      null => null,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      titleTextStyle: Theme.of(context).textTheme.bodyLarge,
      leading: IngredientAvatar(name: name, size: 40),
      title: Text(label),
      subtitle: mark == null
          ? null
          : Text(
              mark.$3,
              style: TextStyle(
                color: mark.$2,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
      trailing: mark == null ? null : Icon(mark.$1, color: mark.$2, size: 22),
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
      style: TextButton.styleFrom(
        backgroundColor: isSaved ? BrandColors.orange : BrandColors.orangeSoft,
        foregroundColor: isSaved ? BrandColors.ink : BrandColors.orangeText,
        padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
        shape: const StadiumBorder(),
      ),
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
  const RecipeCover({
    super.key,
    this.path,
    this.showCredit = true,
    this.aspectRatio = 16 / 9,
  });

  final String? path;
  final bool showCredit;

  /// Width to height. Lists use a wide 16:9; a recipe's own page goes
  /// taller so the food leads.
  final double aspectRatio;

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
                aspectRatio: aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child,
                    if (credit != null && showCredit)
                      Positioned(
                        bottom: 8,
                        right: 8,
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
                  borderRadius: BorderRadius.circular(BrandShapes.tileRadius),
                  child: child,
                ),
              );
            },
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
  }
}
