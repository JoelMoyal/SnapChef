import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/src/features/accounts/application/profile_providers.dart';
import 'package:snapchef/src/features/accounts/data/profile_repository.dart';
import 'package:snapchef/src/features/accounts/presentation/preferences_screen.dart';

Future<void> _openPreferences(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(1179, 6000)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        profileRepositoryProvider.overrideWithValue(StubProfileRepository()),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(context).push(PreferencesScreen.route()),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('leaving without changes does not ask', (tester) async {
    await _openPreferences(tester);

    await _back(tester);

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await _openPreferences(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Vegan'));
    await tester.pumpAndSettle();

    await _back(tester);
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Your food preferences'), findsOneWidget);

    await _back(tester);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('saved changes leave without asking', (tester) async {
    await _openPreferences(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Vegan'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save preferences'));
    await tester.pumpAndSettle();
    await _back(tester);

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });
}
