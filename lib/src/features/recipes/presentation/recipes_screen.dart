import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/food_preferences.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/confirm.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../theme.dart';
import '../../accounts/application/auth_providers.dart';
import '../../ingredients/application/ingredient_scan_controller.dart';
import '../../ingredients/application/recommendation_engine.dart';
import '../../ingredients/application/recommendation_providers.dart';
import '../../ingredients/data/recommendation_repository.dart';
import '../application/recipe_providers.dart';
import 'recipe_editor.dart';
import 'recipe_page.dart';

/// Owner: Newton — recipes & community.
///
/// Browse recipes or open your collection, narrow by meal type or cuisine,
/// and scroll; more recipes load at the end of the list.
class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({super.key});

  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  final _searchField = TextEditingController();
  Timer? _searchDelay;
  RecipeList _list = RecipeList.catalog;
  String? _meal, _cuisine;
  String _search = '';

  /// Pages of the current list loaded so far.
  int _pages = 1;

  @override
  void dispose() {
    _searchDelay?.cancel();
    _searchField.dispose();
    super.dispose();
  }

  RecipeQuery _query(int page) => (
    list: _list,
    meal: _meal,
    cuisine: _cuisine,
    search: _search.isEmpty ? null : _search,
    page: page,
  );

  bool get _narrowed => _meal != null || _cuisine != null || _search.isNotEmpty;

  /// Changes what is shown and starts again from the first page.
  void _show(VoidCallback change) => setState(() {
    change();
    _pages = 1;
  });

  // Waits for a pause in typing so every letter isn't a new query.
  void _searchChanged(String text) {
    _searchDelay?.cancel();
    _searchDelay = Timer(
      const Duration(milliseconds: 350),
      () => _show(() => _search = text.trim()),
    );
  }

  void _clearFilters() {
    _searchDelay?.cancel();
    _searchField.clear();
    _show(() {
      _meal = null;
      _cuisine = null;
      _search = '';
    });
  }

  Future<void> _pickFilters(List<String> meals, List<String> cuisines) async {
    FocusScope.of(context).unfocus();
    var meal = _meal;
    var cuisine = _cuisine;
    final picked =
        await showModalBottomSheet<({String? meal, String? cuisine})>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          useSafeArea: true,
          builder: (context) => StatefulBuilder(
            builder: (context, update) => SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  8,
                  24,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Filter recipes',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 24),
                    DropdownButtonFormField<String>(
                      key: ValueKey('meal-$meal'),
                      initialValue: meal ?? '',
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Meal type'),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Any meal'),
                        ),
                        for (final value in {...meals, if (meal != null) meal!})
                          DropdownMenuItem(value: value, child: Text(value)),
                      ],
                      onChanged: (value) =>
                          update(() => meal = value == '' ? null : value),
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      key: ValueKey('cuisine-$cuisine'),
                      initialValue: cuisine ?? '',
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Cuisine'),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Any cuisine'),
                        ),
                        for (final value in {
                          ...cuisines,
                          if (cuisine != null) cuisine!,
                        })
                          DropdownMenuItem(value: value, child: Text(value)),
                      ],
                      onChanged: (value) =>
                          update(() => cuisine = value == '' ? null : value),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () =>
                          Navigator.of(context)
                              .pop((meal: meal, cuisine: cuisine)),
                      child: const Text('Apply filters'),
                    ),
                    TextButton(
                      onPressed: () => update(() {
                        meal = null;
                        cuisine = null;
                      }),
                      child: const Text('Reset filters'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    if (!mounted || picked == null) return;
    _show(() {
      _meal = picked.meal;
      _cuisine = picked.cuisine;
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(recommendationPreferencesProvider);
    ref.invalidate(recipeListProvider);
    setState(() => _pages = 1);
    await ref.read(recipeListProvider(_query(0)).future);
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(recipeOptionsProvider).valueOrNull ?? const [];
    List<String> choices(String kind) => [
      for (final option in options)
        if (option['kind'] == kind) option['value'] as String,
    ];
    final preferences = ref.watch(recommendationPreferencesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _SearchField(
                  controller: _searchField,
                  onChanged: _searchChanged,
                  onClear: () {
                    _searchDelay?.cancel();
                    _searchField.clear();
                    _show(() => _search = '');
                  },
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: BrandColors.card,
                  fixedSize: const Size.square(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: BrandColors.separator),
                  ),
                ),
                tooltip: 'Filter recipes',
                onPressed: () =>
                    _pickFilters(choices('meal'), choices('cuisine')),
                icon: Badge(
                  isLabelVisible: _meal != null || _cuisine != null,
                  child: Icon(
                    adaptiveIcon(
                      context,
                      Icons.tune,
                      CupertinoIcons.slider_horizontal_3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _ListSwitcher(
            value: _list,
            onChanged: (list) => _show(() => _list = list),
            onCreate: () => openRecipeEditor(context, ref),
          ),
        ),
        if (_meal != null || _cuisine != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(child: Text([?_meal, ?_cuisine].join(' · '))),
                TextButton(
                  onPressed: () => _show(() {
                    _meal = null;
                    _cuisine = null;
                  }),
                  child: const Text('Clear filters'),
                ),
              ],
            ),
          ),
        if (preferences.hasError ||
            (preferences.hasValue && preferences.value == null))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Your allergen preferences couldn’t be loaded. Check '
              'ingredients carefully.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Expanded(child: _results(preferences.valueOrNull)),
      ],
    );
  }

  Widget _results(FoodPreferences? preferences) {
    final first = ref.watch(recipeListProvider(_query(0)));
    if (first.isLoading && !first.hasValue) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (first.hasError) {
      return _Message(
        icon: Icons.cloud_off_outlined,
        title: 'Couldn’t load recipes',
        body: recipeError(first.error!),
        action: FilledButton(
          onPressed: () => ref.invalidate(recipeListProvider(_query(0))),
          child: const Text('Try again'),
        ),
      );
    }

    // Gather the loaded pages. The list ends at the first short page.
    final rows = <Map<String, dynamic>>[];
    var loadingMore = false;
    Object? moreError;
    var hasMore = false;
    for (var page = 0; page < _pages; page++) {
      final result = ref.watch(recipeListProvider(_query(page)));
      if (result.hasError) {
        moreError = result.error;
        break;
      }
      if (!result.hasValue) {
        loadingMore = true;
        break;
      }
      rows.addAll(result.value!);
      hasMore = result.value!.length == recipePageSize;
      if (!hasMore) break;
    }

    if (rows.isEmpty) return _empty();

    final footer = moreError != null
        ? Center(
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(recipeListProvider(_query(_pages - 1))),
              child: const Text('Couldn’t load more. Try again'),
            ),
          )
        : loadingMore
        ? const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator.adaptive()),
          )
        : hasMore
        ? _LoadMore(onShown: () => setState(() => _pages++))
        : const SizedBox(height: 16);

    return RefreshIndicator.adaptive(
      onRefresh: _refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: rows.length + 1,
        itemBuilder: (context, i) => i == rows.length
            ? footer
            : _RecipeCard(row: rows[i], list: _list, preferences: preferences),
      ),
    );
  }

  Widget _empty() {
    if (_narrowed) {
      return _Message(
        icon: Icons.search_off,
        title: 'No recipes match',
        body: 'Try another word or fewer filters.',
        action: OutlinedButton(
          onPressed: _clearFilters,
          child: const Text('Clear search and filters'),
        ),
      );
    }
    return switch (_list) {
      RecipeList.mine => _Message(
        icon: Icons.edit_note,
        title: 'No recipes of yours yet',
        body:
            'Write down a recipe you love. You can keep it private or '
            'share it with the community.',
        action: FilledButton.icon(
          onPressed: () => openRecipeEditor(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('Create a recipe'),
        ),
      ),
      RecipeList.saved => const _Message(
        icon: Icons.bookmark_border,
        title: 'Nothing saved yet',
        body: 'Tap Save recipe on any recipe to keep it here.',
      ),
      RecipeList.community => const _Message(
        icon: Icons.groups_outlined,
        title: 'No community recipes yet',
        body: 'Publish one of your recipes to share it here.',
      ),
      RecipeList.catalog => const _Message(
        icon: Icons.menu_book_outlined,
        title: 'No recipes here yet',
        body: 'Pull down to refresh.',
      ),
    };
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search recipes',
          isDense: true,
          prefixIcon: Icon(
            adaptiveIcon(context, Icons.search, CupertinoIcons.search),
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.clear),
                  onPressed: onClear,
                ),
          border: useCupertino(context)
              ? null
              : OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
        ),
      ),
    );
  }
}

/// Two destinations; their source picker keeps all existing lists accessible.
class _ListSwitcher extends StatelessWidget {
  const _ListSwitcher({
    required this.value,
    required this.onChanged,
    required this.onCreate,
  });

  final RecipeList value;
  final ValueChanged<RecipeList> onChanged;
  final VoidCallback onCreate;

  static String label(RecipeList list) => switch (list) {
    RecipeList.catalog => 'SnapChef recipes',
    RecipeList.community => 'Community',
    RecipeList.saved => 'Saved',
    RecipeList.mine => 'Created by me',
  };

  @override
  Widget build(BuildContext context) {
    final personal = value == RecipeList.mine || value == RecipeList.saved;
    void select(bool personal) =>
        onChanged(personal ? RecipeList.saved : RecipeList.catalog);
    final lists = personal
        ? [RecipeList.saved, RecipeList.mine]
        : [RecipeList.catalog, RecipeList.community];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (useCupertino(context))
          CupertinoSlidingSegmentedControl<bool>(
            groupValue: personal,
            onValueChanged: (value) {
              if (value != null) select(value);
            },
            children: const {
              false: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Browse'),
              ),
              true: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('My recipes'),
              ),
            },
          )
        else
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Browse')),
              ButtonSegment(value: true, label: Text('My recipes')),
            ],
            selected: {personal},
            showSelectedIcon: false,
            onSelectionChanged: (selection) => select(selection.single),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: PopupMenuButton<RecipeList>(
                  tooltip: 'Choose recipe collection',
                  initialValue: value,
                  onSelected: onChanged,
                  itemBuilder: (_) => [
                    for (final list in lists)
                      CheckedPopupMenuItem(
                        value: list,
                        checked: value == list,
                        child: Text(label(list)),
                      ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label(value),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        const Icon(Icons.expand_more, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add, size: 19),
              label: const Text('New'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Shown at the end of a full page; asks for the next one.
class _LoadMore extends StatefulWidget {
  const _LoadMore({required this.onShown});

  final VoidCallback onShown;

  @override
  State<_LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<_LoadMore> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onShown();
    });
  }

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(16),
    child: Center(child: CircularProgressIndicator.adaptive()),
  );
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({
    required this.row,
    required this.list,
    required this.preferences,
  });

  final Map<String, dynamic> row;
  final RecipeList list;
  final FoodPreferences? preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final recipe = RecipeCandidate.fromRow(row);
    final conflicts = preferences == null
        ? const <String>[]
        : allergenConflicts(recipe, preferences!);
    final author = recipe.authorFirstName;
    final private = row['visibility'] == 'private';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SurfaceCard(
        radius: BrandShapes.cardRadius - 4,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RecipeDetailScreen(id: recipe.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            children: [
              RecipeThumbnail(path: recipe.photoPath, size: 76),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        recipe.mealType,
                        recipe.cuisine,
                        // Your own list doesn't need your name on every card.
                        if (list != RecipeList.mine && author.isNotEmpty)
                          'by $author',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    // Only your own recipes can be private.
                    if (list == RecipeList.mine && private)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 14,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text('Private', style: theme.textTheme.labelSmall),
                          ],
                        ),
                      ),
                    if (conflicts.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: colors.error,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Contains ${conflicts.join(', ')}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                adaptiveIcon(
                  context,
                  Icons.chevron_right,
                  CupertinoIcons.chevron_forward,
                ),
                color: colors.onSurfaceVariant,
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
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      // Scrollable so pull-to-refresh and small screens work.
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      children: [
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: BrandColors.orangeSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: BrandColors.orangeText),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (action != null) ...[
          const SizedBox(height: 20),
          Center(child: action),
        ],
      ],
    );
  }
}

/// Opens the editor for a new recipe, or [recipe] to edit it, and refreshes
/// the lists after a save.
Future<void> openRecipeEditor(
  BuildContext context,
  WidgetRef ref, [
  Map<String, dynamic>? recipe,
]) async {
  final saved = await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => RecipeEditor(recipe: recipe)));
  if (!context.mounted) return;
  if (saved == true) {
    ref.invalidate(recipeListProvider);
    ref.invalidate(recipeDetailProvider);
    ref.invalidate(recipePhotoProvider);
  }
}

/// A recipe opened from the Recipes tab. Uses the same page as Recipe ideas,
/// compared with the ingredients on the Ingredients tab. The owner also gets
/// Edit and Delete.
class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(recipeDetailProvider(id))
        .when(
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Recipe')),
            body: const Center(child: CircularProgressIndicator.adaptive()),
          ),
          error: (_, _) => Scaffold(
            appBar: AppBar(title: const Text('Recipe')),
            body: _Message(
              icon: Icons.lock_outline,
              title: 'Recipe unavailable',
              body: 'It may have been deleted or made private.',
              action: TextButton(
                onPressed: () => ref.invalidate(recipeDetailProvider(id)),
                child: const Text('Try again'),
              ),
            ),
          ),
          data: (row) {
            final recipe = RecipeCandidate.fromRow(row);
            final kitchen = ref.watch(ingredientScanProvider).ingredients;
            final match = kitchen.isEmpty
                ? null
                : matchRecipe(
                    recipe,
                    kitchen,
                    assumeStaples: ref.watch(assumePantryStaplesProvider),
                  );
            final user = ref.watch(authStateProvider).valueOrNull;
            final own = user != null && row['owner_id'] == user.id;
            final published = row['visibility'] == 'published';
            return RecipePage(
              recipe: recipe,
              match: match,
              canSave: published,
              note: !own
                  ? null
                  : published
                  ? 'Published: other cooks can see and save it.'
                  : 'Private: only you can see it.',
              actions: own ? [_OwnerActions(row: row)] : const [],
            );
          },
        );
  }
}

/// Edit and Delete, for the recipe's owner.
class _OwnerActions extends ConsumerStatefulWidget {
  const _OwnerActions({required this.row});

  final Map<String, dynamic> row;

  @override
  ConsumerState<_OwnerActions> createState() => _OwnerActionsState();
}

class _OwnerActionsState extends ConsumerState<_OwnerActions> {
  bool _busy = false;

  Future<void> _delete() async {
    final confirmed = await confirm(
      context,
      title: 'Delete recipe?',
      message:
          'The recipe and everyone’s bookmarks of it will be removed. '
          'This can’t be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(recipeRepositoryProvider)
          .delete(widget.row['id'] as String);
      ref.invalidate(recipeListProvider);
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Recipe deleted')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(recipeError(error))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => openRecipeEditor(context, ref, widget.row),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit recipe'),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: error),
          onPressed: _busy ? null : _delete,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete recipe'),
        ),
      ],
    );
  }
}
