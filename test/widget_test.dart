import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snapchef/src/app.dart';
import 'package:snapchef/src/features/accounts/application/auth_providers.dart';
import 'package:snapchef/src/features/accounts/data/auth_repository.dart';
import 'package:snapchef/src/features/ingredients/application/ingredient_providers.dart';
import 'package:snapchef/src/features/ingredients/data/ingredient_list_store.dart';

void main() {
  testWidgets('App boots and shows the SnapChef shell when signed in', (
    tester,
  ) async {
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

    // Let the auth state resolve.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // The three navigation tabs should be present; the first is open.
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Ingredients'), findsWidgets);
    expect(find.text('Recipes'), findsWidgets);
    expect(find.text('Account'), findsWidgets);
  });

  testWidgets('tabs keep their state when you switch away and back', (
    tester,
  ) async {
    final auth = StubAuthRepository(latency: Duration.zero);
    await auth.signUp(
      firstName: 'Ana',
      lastName: 'Lopez',
      email: 'ana@example.com',
      password: 'password123',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          ingredientListStoreProvider.overrideWithValue(
            MemoryIngredientListStore(),
          ),
        ],
        child: const SnapChefApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Type ingredients'));
    await tester.pumpAndSettle();

    // A half-typed ingredient on the Ingredients tab.
    await tester.enterText(
      find.widgetWithText(TextField, 'Add an ingredient'),
      'basil',
    );
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Food preferences'), findsOneWidget);

    await tester.tap(find.text('Ingredients').last);
    await tester.pumpAndSettle();
    expect(find.text('basil'), findsOneWidget);
  });
}
