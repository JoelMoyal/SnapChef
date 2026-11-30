import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/confirm.dart';
import '../application/auth_providers.dart';
import 'preferences_screen.dart';

/// Owner: Hetal — accounts & preferences (meal types, cuisines, allergens).
///
/// Who's signed in, then a short settings list.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirm(
      context,
      title: 'Log out?',
      message: 'You can log back in any time with your email and password.',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (confirmed) await ref.read(authRepositoryProvider).logOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = ref.watch(authStateProvider).valueOrNull;
    final name = user == null
        ? ''
        : '${user.firstName} ${user.lastName}'.trim();
    final initials = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final chevron = Icon(
      adaptiveIcon(
        context,
        Icons.chevron_right,
        CupertinoIcons.chevron_forward,
      ),
      color: colors.onSurfaceVariant,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        if (user != null)
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: initials.isEmpty
                    ? const Icon(Icons.person_outline)
                    : Text(initials, style: theme.textTheme.titleMedium),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name.isNotEmpty)
                      Text(name, style: theme.textTheme.titleMedium),
                    Text(
                      user.email,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        const SizedBox(height: 24),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  adaptiveIcon(
                    context,
                    Icons.restaurant_outlined,
                    CupertinoIcons.slider_horizontal_3,
                  ),
                ),
                title: const Text('Food preferences'),
                subtitle: const Text('Diet, cuisines and allergens'),
                trailing: chevron,
                onTap: () =>
                    Navigator.of(context).push(PreferencesScreen.route()),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: Icon(
                  adaptiveIcon(
                    context,
                    Icons.logout,
                    CupertinoIcons.square_arrow_right,
                  ),
                  color: colors.error,
                ),
                title: Text('Log out', style: TextStyle(color: colors.error)),
                onTap: () => _logOut(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
