import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/src/app.dart';
import 'package:snapchef/src/core/models/app_user.dart';
import 'package:snapchef/src/core/models/ingredient.dart';
import 'package:snapchef/src/features/accounts/application/auth_providers.dart';
import 'package:snapchef/src/features/accounts/application/profile_providers.dart';
import 'package:snapchef/src/features/accounts/data/profile_repository.dart';
import 'package:snapchef/src/features/accounts/presentation/preferences_screen.dart';
import 'package:snapchef/src/features/ingredients/application/ingredient_providers.dart';
import 'package:snapchef/src/features/ingredients/application/recommendation_providers.dart';
import 'package:snapchef/src/features/ingredients/data/ingredient_list_store.dart';
import 'package:snapchef/src/features/ingredients/data/recommendation_repository.dart';
import 'package:snapchef/src/features/ingredients/presentation/recommendations_screen.dart';
import 'package:snapchef/src/features/recipes/application/recipe_providers.dart';
import 'package:snapchef/src/features/recipes/presentation/recipe_page.dart';
import 'package:snapchef/src/features/recipes/presentation/recipes_screen.dart';
import 'package:snapchef/src/theme.dart';

import '../tool/design_preview.dart';

Future<void> pumpDesign(
  WidgetTester tester,
  Widget home, {
  double scale = 1,
  TargetPlatform platform = TargetPlatform.iOS,
}) async {
  tester.view
    ..physicalSize = const Size(320, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final recipes = PreviewRecipes('local');
  final kitchen = MemoryIngredientListStore()
    ..lists['local'] = ['Tomatoes', 'Eggs', 'Spinach', 'Rice'];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(
              id: 'local',
              email: 'local@example.test',
              firstName: 'Demo',
              lastName: 'Chef',
            ),
          ),
        ),
        profileRepositoryProvider.overrideWithValue(StubProfileRepository()),
        ingredientListStoreProvider.overrideWithValue(kitchen),
        recipeRepositoryProvider.overrideWithValue(recipes),
        recommendationRepositoryProvider.overrideWithValue(recipes),
        confirmedIngredientsProvider.overrideWith(
          (ref) => [Ingredient.named('Tomatoes'), Ingredient.named('Eggs')],
        ),
      ],
      child: MaterialApp(
        theme: buildSnapChefTheme(platform),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'core screens fit a small phone on $platform at ${scale}x text',
        (tester) async {
          for (final screen in <Widget>[
            const HomeShell(),
            const RecommendationsScreen(),
            const Scaffold(body: RecipesScreen()),
            const PreferencesScreen(),
            RecipePage(
              recipe: RecipeCandidate.fromRow(
                PreviewRecipes('local').rows.first,
              ),
            ),
          ]) {
            // A fresh scope resets navigation and drafts between screens.
            await tester.pumpWidget(const SizedBox.shrink());
            await pumpDesign(tester, screen, scale: scale, platform: platform);
            expect(
              tester.takeException(),
              isNull,
              reason: screen.runtimeType.toString(),
            );
          }
        },
      );
    }
  }

  testWidgets('a recipe saved from ideas appears in My recipes', (
    tester,
  ) async {
    await pumpDesign(tester, const HomeShell());
    await tester.tap(find.text('Find recipes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tomato and egg stir-fry'));
    await tester.tap(find.text('Tomato and egg stir-fry'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save recipe'));
    await tester.tap(find.text('Save recipe'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recipes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My recipes'));
    await tester.pumpAndSettle();
    expect(find.text('Tomato and egg stir-fry'), findsOneWidget);
    expect(find.text('Spinach rice'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing recipe photos leave the title near the top', (
    tester,
  ) async {
    final recipe = PreviewRecipes('local').rows.first
      ..['photo_path'] = 'missing';
    await pumpDesign(
      tester,
      RecipePage(recipe: RecipeCandidate.fromRow(recipe)),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Tomato and egg stir-fry')).dy,
      lessThan(120),
    );
  });
}
