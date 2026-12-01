import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/src/app.dart';
import 'package:snapchef/src/core/models/ingredient.dart';
import 'package:snapchef/src/features/accounts/application/auth_providers.dart';
import 'package:snapchef/src/features/accounts/application/profile_providers.dart';
import 'package:snapchef/src/features/accounts/data/auth_repository.dart';
import 'package:snapchef/src/features/accounts/data/profile_repository.dart';
import 'package:snapchef/src/features/ingredients/application/ingredient_providers.dart';
import 'package:snapchef/src/features/ingredients/application/recommendation_providers.dart';
import 'package:snapchef/src/features/ingredients/presentation/ingredients_screen.dart';
import 'package:snapchef/src/features/ingredients/presentation/recommendations_screen.dart';
import 'package:snapchef/src/theme.dart';

import 'features/ingredients/fakes.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget home, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          StubAuthRepository(latency: Duration.zero),
        ),
        profileRepositoryProvider.overrideWithValue(StubProfileRepository()),
        ...overrides,
      ],
      child: MaterialApp(theme: snapChefTheme, home: home),
    );

void main() {
  testWidgets('the shell uses the iOS tab bar', (tester) async {
    final auth = StubAuthRepository(latency: Duration.zero);
    await auth.signUp(
      firstName: 'Ana',
      lastName: 'Lopez',
      email: 'ana@example.com',
      password: 'password123',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: const SnapChefApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoTabBar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.widgetWithText(AppBar, 'Ingredients'), findsOneWidget);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Account'), findsOneWidget);
  }, variant: _iOS);

  testWidgets('recommendations use native iOS controls', (tester) async {
    await tester.pumpWidget(
      _app(
        const RecommendationsScreen(),
        overrides: [
          recommendationRepositoryProvider.overrideWithValue(
            FakeRecommendationRepository([
              testRecipe('Fried egg', ['eggs', 'salt']),
            ]),
          ),
          confirmedIngredientsProvider.overrideWith(
            (ref) => [Ingredient.named('eggs')],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pantry staples'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoSwitch), findsOneWidget);
    expect(find.text('You have everything'), findsOneWidget);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    expect(find.text('Missing: salt'), findsOneWidget);
  }, variant: _iOS);

  testWidgets('renaming an ingredient uses an iOS alert', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(body: IngredientsScreen()),
        overrides: [
          photoPickerProvider.overrideWithValue(FakePhotoPicker()),
          ingredientRepositoryProvider.overrideWithValue(
            FakeIngredientRepository(),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Type ingredients'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tomato');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ListTile, 'Tomato'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoAlertDialog), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField), 'Cherry tomato');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Cherry tomato'), findsOneWidget);
  }, variant: _iOS);
}
