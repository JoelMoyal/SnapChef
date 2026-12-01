import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/food_preferences.dart';
import '../../../core/widgets/confirm.dart';
import '../application/profile_providers.dart';
import '../data/profile_repository.dart';

/// Dietary preferences, meal types, cuisines, and allergens to avoid.
/// Originally built by Hetal on the `hetal` branch.
class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const PreferencesScreen());

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  final _dietary = <String>{};
  final _meals = <String>{};
  final _cuisines = <String>{};
  final _allergens = <String>{};
  final _other = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  /// What's saved on the server, to tell whether anything changed.
  FoodPreferences? _saved;

  @override
  void initState() {
    super.initState();
    _other.addListener(_otherChanged);
    _load();
  }

  @override
  void dispose() {
    _other.removeListener(_otherChanged);
    _other.dispose();
    super.dispose();
  }

  // Rebuilds so the discard-changes guard sees typed text.
  void _otherChanged() => setState(() {});

  FoodPreferences get _current => FoodPreferences(
    dietary: {..._dietary},
    mealTypes: {..._meals},
    cuisines: {..._cuisines},
    allergens: {..._allergens},
    otherAllergens: _other.text,
  );

  bool get _hasChanges {
    final saved = _saved;
    if (saved == null) return false;
    final current = _current;
    return !setEquals(saved.dietary, current.dietary) ||
        !setEquals(saved.mealTypes, current.mealTypes) ||
        !setEquals(saved.cuisines, current.cuisines) ||
        !setEquals(saved.allergens, current.allergens) ||
        saved.otherAllergens.trim() != current.otherAllergens.trim();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final prefs = await ref.read(profileRepositoryProvider).loadPreferences();
      if (!mounted) return;
      setState(() {
        _dietary
          ..clear()
          ..addAll(prefs.dietary);
        _meals
          ..clear()
          ..addAll(prefs.mealTypes);
        _cuisines
          ..clear()
          ..addAll(prefs.cuisines);
        _allergens
          ..clear()
          ..addAll(prefs.allergens);
        _other.text = prefs.otherAllergens;
        _saved = _current;
      });
    } on ProfileException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final preferences = _current;
    try {
      await ref.read(profileRepositoryProvider).savePreferences(preferences);
      if (mounted) setState(() => _saved = preferences);
      messenger.showSnackBar(
        const SnackBar(content: Text('Your preferences have been saved.')),
      );
    } on ProfileException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      hasChanges: _hasChanges,
      child: Scaffold(
        appBar: AppBar(title: const Text('Your food preferences')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _LoadError(message: _loadError!, onRetry: _load)
            : _form(context),
        bottomNavigationBar: _loading || _loadError != null
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save preferences'),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AbsorbPointer(
      absorbing: _saving,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Food that works for you.',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Choose what you enjoy and what you need to avoid. All choices are optional.',
          ),
          _Section(
            title: 'Dietary preferences',
            options: FoodPreferences.dietaryOptions,
            selected: _dietary,
            onChanged: () => setState(() {}),
          ),
          _Section(
            title: 'Allergens to avoid',
            subtitle: 'Select all that apply.',
            options: FoodPreferences.allergenOptions,
            selected: _allergens,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _other,
            maxLength: 200,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Other ingredients to avoid',
              hintText: 'For example: mustard',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          _Section(
            title: 'Meal types',
            options: FoodPreferences.mealTypeOptions,
            selected: _meals,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 24),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 12, bottom: 8),
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text('Favorite cuisines', style: theme.textTheme.titleLarge),
            subtitle: Text(
              _cuisines.isEmpty ? 'All cuisines' : _cuisines.join(', '),
              style: theme.textTheme.bodySmall,
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: _Options(
                  options: FoodPreferences.cuisineOptions,
                  selected: _cuisines,
                  onChanged: () => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              'Preferences do not guarantee allergen-free meals. '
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

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<String> options;
  final Set<String> selected;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 12),
          _Options(options: options, selected: selected, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<String> options;
  final Set<String> selected;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final option in options)
        FilterChip(
          label: Text(option),
          selected: selected.contains(option),
          showCheckmark: true,
          onSelected: (on) {
            on ? selected.add(option) : selected.remove(option);
            onChanged();
          },
        ),
    ],
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
