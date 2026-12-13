import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../backend.dart';
import '../../../../recipes/recipe_repository.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/confirm.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../theme.dart';
import '../application/auth_providers.dart';
import 'preferences_screen.dart';

/// Owner: Hetal — accounts & preferences (meal types, cuisines, allergens).
///
/// Who's signed in, then a short settings list.
class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  bool _deleting = false;

  Future<void> _logOut() async {
    final confirmed = await confirm(
      context,
      title: 'Log out?',
      message: 'You can log back in any time with your email and password.',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (confirmed && mounted && !_deleting) {
      await ref.read(authRepositoryProvider).logOut();
    }
  }

  Future<void> _deleteAccount(String userId) async {
    if (_deleting) return;
    final confirmed = await confirm(
      context,
      title: 'Delete your account?',
      message:
          'This permanently deletes your account, food preferences, '
          'and saved recipes. Published recipes stay visible anonymously.',
      confirmLabel: 'Confirm delete',
      destructive: true,
    );
    if (!mounted ||
        !confirmed ||
        _deleting ||
        backend.auth.currentUser?.id != userId) {
      return;
    }

    setState(() => _deleting = true);
    try {
      await RecipeRepository(backend).deleteAccount(keepPublished: true);
    } catch (_) {
      if (mounted && backend.auth.currentUser?.id == userId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete your account. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  /// A guest session can't be reopened, so leaving it loses its data.
  Future<void> _leaveGuestMode(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirm(
      context,
      title: 'Leave guest mode?',
      message:
          'Your ingredients, saved recipes and food preferences from guest '
          'mode will be lost. You can then create an account or log in.',
      confirmLabel: 'Leave guest mode',
      destructive: true,
    );
    if (confirmed) await ref.read(authRepositoryProvider).logOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = ref.watch(authStateProvider).valueOrNull;
    final guest = user?.isGuest ?? false;
    final name = user == null
        ? ''
        : guest
        ? 'Guest'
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

    Widget badge(IconData icon, {bool danger = false}) => Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: danger ? colors.errorContainer : BrandColors.orangeSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 19,
        color: danger ? colors.error : BrandColors.orangeText,
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (user != null)
          SurfaceCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFB061), BrandColors.orange],
                      ),
                    ),
                    child: guest || initials.isEmpty
                        ? const Icon(
                            Icons.person_outline,
                            size: 30,
                            color: BrandColors.ink,
                          )
                        : Text(
                            initials,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: BrandColors.ink,
                            ),
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (name.isNotEmpty)
                          Text(name, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          guest
                              ? 'You’re using SnapChef without an account.'
                              : user.email,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        SurfaceCard(
          child: Column(
            children: [
              ListTile(
                leading: badge(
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
              const Divider(height: 0.5, indent: 66),
              if (guest)
                ListTile(
                  leading: badge(
                    adaptiveIcon(
                      context,
                      Icons.person_add_alt,
                      CupertinoIcons.person_badge_plus,
                    ),
                  ),
                  title: const Text('Create account or log in'),
                  trailing: chevron,
                  onTap: () => _leaveGuestMode(context, ref),
                )
              else
                ListTile(
                  leading: badge(
                    adaptiveIcon(
                      context,
                      Icons.logout,
                      CupertinoIcons.square_arrow_right,
                    ),
                    danger: true,
                  ),
                  title: Text('Log out', style: TextStyle(color: colors.error)),
                  onTap: _deleting ? null : _logOut,
                ),
              if (!guest && user != null) ...[
                const Divider(height: 0.5, indent: 66),
                ListTile(
                  leading: badge(
                    adaptiveIcon(
                      context,
                      Icons.delete_outline,
                      CupertinoIcons.delete,
                    ),
                    danger: true,
                  ),
                  title: Text(
                    _deleting ? 'Deleting account…' : 'Delete account',
                    style: TextStyle(color: colors.error),
                  ),
                  onTap: _deleting ? null : () => _deleteAccount(user.id),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
