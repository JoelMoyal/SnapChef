import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/snapchef_logo.dart';
import '../application/auth_providers.dart';
import '../data/auth_repository.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _joining = false;

  Future<void> _continueAsGuest() async {
    setState(() => _joining = true);
    try {
      await ref.read(authRepositoryProvider).continueAsGuest();
      // On success the auth gate swaps to the main app.
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.error == AuthError.guestUnavailable
                ? 'Guest mode isn’t available right now. '
                      'Create an account or log in instead.'
                : 'We couldn’t connect. Check your connection and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SnapChefLogo(size: 40, vertical: true),
                    const SizedBox(height: 16),
                    Text(
                      'Snap your ingredients. Get recipes you can cook tonight.',
                      style: text.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              FilledButton(
                style: _bigButton,
                onPressed: () =>
                    Navigator.of(context).push(SignupScreen.route()),
                child: const Text('Create account'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: _bigButton,
                onPressed: () =>
                    Navigator.of(context).push(LoginScreen.route()),
                child: const Text('Log in'),
              ),
              const SizedBox(height: 8),
              TextButton(
                style: _bigButton,
                onPressed: _joining ? null : _continueAsGuest,
                child: _joining
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Opening SnapChef as a guest',
                        ),
                      )
                    : const Text('Continue as guest'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _bigButton = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size.fromHeight(52)),
);
