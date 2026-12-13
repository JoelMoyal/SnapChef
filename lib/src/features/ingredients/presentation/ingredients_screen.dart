import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/ingredient.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/ingredient_avatar.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../theme.dart';
import '../application/ingredient_scan_controller.dart';
import '../data/ingredient_repository.dart';
import '../data/photo_picker.dart';
import 'recommendations_screen.dart';

/// Owner: Joël — ingredient capture & recommendations.
///
/// Take or choose a photo, check what was recognized, fix it by hand, then
/// confirm the list for recommendations. Typing ingredients always works, so a
/// failed scan never blocks the user.
class IngredientsScreen extends ConsumerStatefulWidget {
  const IngredientsScreen({super.key});

  @override
  ConsumerState<IngredientsScreen> createState() => _IngredientsScreenState();
}

class _IngredientsScreenState extends ConsumerState<IngredientsScreen> {
  final _newIngredient = TextEditingController();
  final _newIngredientFocus = FocusNode();
  bool _showManualEntry = false;

  /// The first row, which is the newest ingredient.
  final _newestIngredient = GlobalKey();

  IngredientScanController get _scanner =>
      ref.read(ingredientScanProvider.notifier);

  @override
  void dispose() {
    _newIngredient.dispose();
    _newIngredientFocus.dispose();
    super.dispose();
  }

  void _openManualEntry() {
    setState(() => _showManualEntry = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _newIngredientFocus.requestFocus();
    });
  }

  void _addTyped() {
    final text = _newIngredient.text;
    if (text.trim().isEmpty) {
      _newIngredientFocus.unfocus();
      return;
    }
    _newIngredient.clear();
    if (_scanner.add(text) == 0) {
      _showSnackBar(
        const SnackBar(content: Text('That’s already on your list.')),
      );
      return;
    }
    // With the keyboard up the list sits below the fold. Scroll just enough
    // to show the new row, so people can see what they've added.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _newestIngredient.currentContext;
      if (row == null || !row.mounted) return;
      Scrollable.ensureVisible(
        row,
        duration: const Duration(milliseconds: 200),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  Future<void> _rename(Ingredient ingredient) async {
    final name = await showAdaptiveDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(name: ingredient.name),
    );
    if (name != null) _scanner.rename(ingredient.id, name);
  }

  void _remove(Ingredient ingredient) {
    final index = _scanner.remove(ingredient.id);
    _showSnackBar(
      SnackBar(
        content: Text('Removed ${ingredient.name}'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _scanner.restore(index, ingredient),
        ),
      ),
    );
  }

  void _clear() {
    final removed = _scanner.clear();
    _showSnackBar(
      SnackBar(
        content: Text(
          removed.length == 1
              ? 'Removed 1 ingredient'
              : 'Removed ${removed.length} ingredients',
        ),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _scanner.restoreAll(removed),
        ),
      ),
    );
  }

  void _showSnackBar(SnackBar snackBar) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  void _findRecipes() {
    FocusScope.of(context).unfocus();
    _scanner.confirm();
    Navigator.of(context).push(RecommendationsScreen.route());
  }

  @override
  Widget build(BuildContext context) {
    final scan = ref.watch(ingredientScanProvider);
    final theme = Theme.of(context);
    final ingredients = scan.ingredients;
    final status = scan.status;
    // The newest rows come first, so these are the ones the last photo added.
    final justFound = status is ScanSucceeded ? status.added : 0;

    return Column(
      children: [
        Expanded(
          // Not a lazy list: the newest row must exist to scroll it into view.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ScanCard(
                  analyzing: status is ScanAnalyzing ? status.photo : null,
                  onTakePhoto: () => _scanner.scan(PhotoSource.camera),
                  onChoosePhoto: () => _scanner.scan(PhotoSource.gallery),
                  onTypeIngredients: _openManualEntry,
                ),
                _ScanStatusView(
                  status: status,
                  onRetry: _scanner.retry,
                  onTypeInstead: _openManualEntry,
                ),
                const SizedBox(height: 24),
                if (_showManualEntry) ...[
                  TextField(
                    controller: _newIngredient,
                    focusNode: _newIngredientFocus,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    // Keeps the keyboard open to type several in a row.
                    onEditingComplete: _addTyped,
                    decoration: InputDecoration(
                      labelText: 'Add an ingredient',
                      hintText: 'For example: eggs, spinach',
                      // iOS uses the theme's filled field instead.
                      border: useCupertino(context)
                          ? null
                          : const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          adaptiveIcon(
                            context,
                            Icons.add,
                            CupertinoIcons.add_circled_solid,
                          ),
                        ),
                        tooltip: 'Add ingredient',
                        onPressed: _addTyped,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          ingredients.isEmpty
                              ? 'Your ingredients'
                              : 'Your ingredients (${ingredients.length})',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      if (ingredients.isNotEmpty)
                        TextButton(
                          onPressed: _clear,
                          child: const Text('Clear'),
                        ),
                    ],
                  ),
                ),
                if (status is ScanSucceeded)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _FoundNotice(added: status.added),
                  ),
                const SizedBox(height: 12),
                if (ingredients.isEmpty)
                  const _EmptyKitchen()
                else ...[
                  SurfaceCard(
                    child: Column(
                      children: [
                        for (final (i, ingredient) in ingredients.indexed) ...[
                          if (i > 0) const Divider(height: 0.5, indent: 72),
                          _IngredientRow(
                            key: i == 0
                                ? _newestIngredient
                                : ValueKey(ingredient.id),
                            ingredient: ingredient,
                            justFound: i < justFound,
                            onRename: () => _rename(ingredient),
                            onRemove: () => _remove(ingredient),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Tap a name to edit it.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (_showManualEntry)
                  _QuickAdd(
                    onList: {
                      for (final ingredient in ingredients) ingredient.id,
                    },
                    onAdd: _scanner.add,
                  ),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: BrandColors.background,
            border: Border(top: BorderSide(color: BrandColors.separator)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: ingredients.isEmpty || scan.analyzing
                    ? null
                    : _findRecipes,
                icon: Icon(
                  adaptiveIcon(
                    context,
                    Icons.restaurant_menu,
                    CupertinoIcons.search,
                  ),
                ),
                label: const Text('Find recipes'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One-tap buttons for common ingredients that aren't on the list yet,
/// taken from the ingredients the starter recipes use most.
class _QuickAdd extends StatelessWidget {
  const _QuickAdd({required this.onList, required this.onAdd});

  static const suggestions = [
    'Eggs',
    'Tomatoes',
    'Onion',
    'Garlic',
    'Rice',
    'Cheese',
    'Milk',
    'Butter',
    'Spinach',
    'Bell pepper',
    'Chicken',
    'Potatoes',
    'Lime',
    'Ginger',
  ];

  /// Ids of ingredients already on the list.
  final Set<String> onList;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final names = [
      for (final name in suggestions)
        if (!onList.contains(Ingredient.keyFor(name))) name,
    ].take(3);
    if (names.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quick add', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in names)
                ActionChip(
                  avatar: Icon(
                    adaptiveIcon(context, Icons.add, CupertinoIcons.add),
                    size: 18,
                  ),
                  label: Text(name),
                  tooltip: 'Add $name',
                  onPressed: () => onAdd(name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What went wrong with the last scan, below the scan card. Progress shows in
/// the card and success next to the list.
class _ScanStatusView extends StatelessWidget {
  const _ScanStatusView({
    required this.status,
    required this.onRetry,
    required this.onTypeInstead,
  });

  final ScanStatus status;
  final VoidCallback onRetry;
  final VoidCallback onTypeInstead;

  @override
  Widget build(BuildContext context) {
    final typeInstead = (label: 'Type instead', onPressed: onTypeInstead);
    final Widget? child = switch (status) {
      ScanIdle() || ScanAnalyzing() || ScanSucceeded() => null,
      ScanFoundNothing() => _Notice(
        icon: Icons.search_off,
        message:
            'We couldn’t spot any ingredients in that photo. Try a closer, '
            'brighter shot.',
        actions: [typeInstead],
      ),
      ScanPickFailed(:final source, :final error) => _Notice(
        icon: Icons.no_photography_outlined,
        isError: true,
        message: _pickFailedMessage(source, error),
        actions: [typeInstead],
      ),
      ScanFailed(:final error) => _Notice(
        icon: error == IngredientDetectionError.offline
            ? Icons.wifi_off
            : Icons.error_outline,
        isError: true,
        message: _detectionFailedMessage(error),
        actions: [
          if (error.isRetryable) (label: 'Try again', onPressed: onRetry),
          typeInstead,
        ],
      ),
    };
    if (child == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 16), child: child);
  }

  static String _pickFailedMessage(
    PhotoSource source,
    PhotoPickerError error,
  ) => switch ((source, error)) {
    (PhotoSource.camera, PhotoPickerError.accessDenied) =>
      'SnapChef can’t use your camera. Allow camera access in Settings, or '
          'choose a photo or type your ingredients instead.',
    (PhotoSource.gallery, PhotoPickerError.accessDenied) =>
      'SnapChef can’t open your photos. Allow photo access in Settings, or '
          'take a photo or type your ingredients instead.',
    (_, PhotoPickerError.noCamera) =>
      'This device doesn’t have a camera. Choose a photo or type your '
          'ingredients instead.',
    (_, PhotoPickerError.failed) =>
      'We couldn’t open that photo. Try another one, or type your '
          'ingredients instead.',
  };

  static String _detectionFailedMessage(IngredientDetectionError error) =>
      switch (error) {
        IngredientDetectionError.offline =>
          'You’re offline. Check your connection and try again.',
        IngredientDetectionError.timeout =>
          'Analyzing your photo took too long. Please try again.',
        IngredientDetectionError.busy =>
          'Ingredient scanning is busy right now. Wait a minute and try again.',
        IngredientDetectionError.invalidPhoto =>
          'We can’t read that photo. Try a different one.',
        IngredientDetectionError.signedOut =>
          'Your session has expired. Log out and back in to scan photos.',
        IngredientDetectionError.failed =>
          'We couldn’t analyze that photo. Please try again.',
      };
}

/// Photo capture stays the primary entry point, even with a saved list.
class _ScanCard extends StatelessWidget {
  const _ScanCard({
    required this.analyzing,
    required this.onTakePhoto,
    required this.onChoosePhoto,
    required this.onTypeIngredients,
  });

  final Photo? analyzing;
  final VoidCallback onTakePhoto;
  final VoidCallback onChoosePhoto;
  final VoidCallback onTypeIngredients;

  static const _radius = BrandShapes.cardRadius + 4;

  @override
  Widget build(BuildContext context) {
    final photo = analyzing;
    if (photo != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(_radius),
        child: _ScanningPhoto(photo: photo),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF9B34), BrandColors.orange, Color(0xFFFF6F00)],
          stops: [0, 0.55, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33FF7A00),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: const _Viewfinder(color: Color(0x4D1A1A1A)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'What’s in your kitchen?',
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(color: BrandColors.ink),
              ),
              const SizedBox(height: 8),
              const Text(
                'Snap your fridge, pantry or groceries. We’ll list what we see.',
                style: TextStyle(color: BrandColors.ink, height: 1.4),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: BrandColors.ink,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(60),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                ),
                onPressed: onTakePhoto,
                icon: Icon(
                  adaptiveIcon(
                    context,
                    Icons.photo_camera_outlined,
                    CupertinoIcons.camera_fill,
                  ),
                  size: 24,
                ),
                label: const Text('Take photo'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: BrandColors.ink,
                  backgroundColor: const Color(0x1AFFFFFF),
                  side: const BorderSide(color: BrandColors.ink, width: 1.5),
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: onChoosePhoto,
                icon: Icon(
                  adaptiveIcon(
                    context,
                    Icons.photo_library_outlined,
                    CupertinoIcons.photo_on_rectangle,
                  ),
                  size: 21,
                ),
                label: const Text('Choose photo'),
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: BrandColors.ink,
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: onTypeIngredients,
                icon: Icon(
                  adaptiveIcon(
                    context,
                    Icons.keyboard_outlined,
                    CupertinoIcons.keyboard,
                  ),
                  size: 20,
                ),
                label: const Text('Type ingredients'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The photo being analyzed, filling the viewfinder, with a scan line
/// sweeping over it. The sweep stops when Reduce Motion is on.
class _ScanningPhoto extends StatefulWidget {
  const _ScanningPhoto({required this.photo});

  final Photo photo;

  @override
  State<_ScanningPhoto> createState() => _ScanningPhotoState();
}

class _ScanningPhotoState extends State<_ScanningPhoto>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 220,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            widget.photo.bytes,
            fit: BoxFit.cover,
            cacheWidth: 900,
            excludeFromSemantics: true,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const ColoredBox(color: BrandColors.ink),
          ),
          // Darkens the edges so the corners and the label stay readable on
          // any photo.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x40000000),
                  Color(0x00000000),
                  Color(0x99000000),
                ],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          if (!still)
            AnimatedBuilder(
              animation: _sweep,
              builder: (context, child) => Align(
                alignment: Alignment(
                  0,
                  -0.8 + 1.6 * Curves.easeInOut.transform(_sweep.value),
                ),
                child: child,
              ),
              child: Container(
                height: 3,
                margin: const EdgeInsets.symmetric(horizontal: 22),
                decoration: BoxDecoration(
                  color: BrandColors.lightOrange,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xCCFF7A00),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          const CustomPaint(painter: _Viewfinder(color: Colors.white)),
          Positioned(
            left: 16,
            bottom: 16,
            child: Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(12, 8, 14, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator.adaptive(
                          strokeWidth: 2,
                        ),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Finding ingredients…',
                        style: TextStyle(
                          color: BrandColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Camera-viewfinder corner marks.
class _Viewfinder extends CustomPainter {
  const _Viewfinder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 10.0;
    const arm = 18.0;
    const radius = 8.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    // One corner drawn at the origin, then turned to each corner in turn.
    final corner = Path()
      ..moveTo(0, arm)
      ..lineTo(0, radius)
      ..arcToPoint(
        const Offset(radius, 0),
        radius: const Radius.circular(radius),
      )
      ..lineTo(arm, 0);
    final right = size.width - inset;
    final bottom = size.height - inset;
    for (final (x, y, turn) in [
      (inset, inset, 0.0),
      (right, inset, 0.5),
      (right, bottom, 1.0),
      (inset, bottom, 1.5),
    ]) {
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(turn * math.pi)
        ..drawPath(corner, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Viewfinder oldDelegate) => oldDelegate.color != color;
}

/// Confirms what the last photo added, right above the ingredients it added.
class _FoundNotice extends StatelessWidget {
  const _FoundNotice({required this.added});

  final int added;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: BrandColors.greenSoft,
          borderRadius: BorderRadius.circular(BrandShapes.tileRadius),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              adaptiveIcon(
                context,
                Icons.check_circle,
                CupertinoIcons.check_mark_circled_solid,
              ),
              color: BrandColors.greenText,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(switch (added) {
                0 => 'Everything in that photo is already on your list.',
                1 => 'Added 1 ingredient from your photo. Check it below.',
                _ =>
                  'Added $added ingredients from your photo. Check them below.',
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width names remain easy to edit and remove at larger text sizes.
class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    super.key,
    required this.ingredient,
    required this.justFound,
    required this.onRename,
    required this.onRemove,
  });

  final Ingredient ingredient;
  final bool justFound;
  final VoidCallback onRename;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 2, 6, 2),
      minVerticalPadding: 10,
      leading: IngredientAvatar(name: ingredient.name),
      title: Text(
        ingredient.name,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
      ),
      subtitle: justFound
          ? const Text(
              'From your photo',
              style: TextStyle(
                color: BrandColors.orangeText,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            )
          : null,
      onTap: onRename,
      trailing: IconButton(
        tooltip: 'Remove ${ingredient.name}',
        onPressed: onRemove,
        icon: Icon(
          adaptiveIcon(context, Icons.cancel, CupertinoIcons.xmark_circle_fill),
          size: 22,
          color: const Color(0xFFC9C2B8),
        ),
      ),
    );
  }
}

/// The list before anything is on it: a quiet placeholder, not an error.
class _EmptyKitchen extends StatelessWidget {
  const _EmptyKitchen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: BrandColors.soft.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(BrandShapes.cardRadius),
        border: Border.all(color: BrandColors.separator),
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: Text(
              '🧺',
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: 30),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Nothing here yet. Take a photo or type an ingredient.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// An outcome message with optional actions; red when something went wrong.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.message,
    this.isError = false,
    this.actions = const [],
  });

  final IconData icon;
  final String message;
  final bool isError;
  final List<({String label, VoidCallback onPressed})> actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = isError
        ? colors.errorContainer
        : colors.surfaceContainerHighest;
    final foreground = isError ? colors.onErrorContainer : colors.onSurface;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(BrandShapes.tileRadius),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: isError ? foreground : colors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message, style: TextStyle(color: foreground)),
                  if (actions.isEmpty)
                    const SizedBox(height: 8)
                  else
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final action in actions)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: foreground,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: action.onPressed,
                            child: Text(action.label),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  // Starts fully selected so typing replaces the old name.
  late final _name = TextEditingController(
    text: widget.name,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_name.text);

  @override
  Widget build(BuildContext context) {
    if (useCupertino(context)) {
      return CupertinoAlertDialog(
        title: const Text('Rename ingredient'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: _name,
            autofocus: true,
            placeholder: 'Name',
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _save(),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: _save,
            child: const Text('Save'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Rename ingredient'),
      content: TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Name',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
