import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'features/accounts/presentation/accounts_screen.dart';
import 'features/accounts/presentation/auth_gate.dart';
import 'features/ingredients/presentation/ingredients_screen.dart';
import 'features/recipes/presentation/recipes_screen.dart';
import 'theme.dart';

/// Root widget of the app.
class SnapChefApp extends StatelessWidget {
  const SnapChefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SnapChef',
      debugShowCheckedModeBanner: false,
      theme: snapChefTheme,
      home: const AuthGate(signedIn: HomeShell()),
    );
  }
}

/// The main navigation shell: one tab per workstream so the three teams can
/// build their areas independently. iPhones get the native iOS tab bar.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const List<Widget> _screens = [
    IngredientsScreen(),
    RecipesScreen(),
    AccountsScreen(),
  ];

  static const _tabs = [
    (
      label: 'Ingredients',
      icon: Icons.camera_alt_outlined,
      selectedIcon: Icons.camera_alt,
      iosIcon: CupertinoIcons.camera,
      iosSelectedIcon: CupertinoIcons.camera_fill,
    ),
    (
      label: 'Recipes',
      icon: Icons.restaurant_menu_outlined,
      selectedIcon: Icons.restaurant_menu,
      iosIcon: CupertinoIcons.book,
      iosSelectedIcon: CupertinoIcons.book_fill,
    ),
    (
      label: 'Account',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      iosIcon: CupertinoIcons.person_crop_circle,
      iosSelectedIcon: CupertinoIcons.person_crop_circle_fill,
    ),
  ];

  /// Tabs opened so far. Each is built on its first visit and then kept, so
  /// switching tabs doesn't reset filters, scroll position or drafts.
  final _opened = <int>{0};

  void _select(int index) => setState(() {
    _index = index;
    _opened.add(index);
  });

  @override
  Widget build(BuildContext context) {
    final ios = isCupertino(Theme.of(context).platform);
    return Scaffold(
      appBar: AppBar(title: Text(_tabs[_index].label)),
      body: IndexedStack(
        index: _index,
        children: [
          for (final (i, screen) in _screens.indexed)
            _opened.contains(i) ? screen : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: ios
          ? CupertinoTabBar(
              height:
                  50 +
                  (MediaQuery.textScalerOf(context).scale(11) - 11).clamp(
                        0,
                        44,
                      ) *
                      2,
              currentIndex: _index,
              onTap: _select,
              activeColor: BrandColors.orangeText,
              items: [
                for (final tab in _tabs)
                  BottomNavigationBarItem(
                    icon: Icon(tab.iosIcon),
                    activeIcon: Icon(tab.iosSelectedIcon),
                    label: tab.label,
                  ),
              ],
            )
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                for (final tab in _tabs)
                  NavigationDestination(
                    icon: Icon(tab.icon),
                    selectedIcon: Icon(tab.selectedIcon),
                    label: tab.label,
                  ),
              ],
            ),
    );
  }
}
