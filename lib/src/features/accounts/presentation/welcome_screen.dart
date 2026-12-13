import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/snapchef_logo.dart';
import '../../../theme.dart';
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
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const _WelcomeArt(),
                        const SizedBox(height: 28),
                        const SnapChefLogo(size: 38, showIcon: false),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'Snap your ingredients. Get recipes you can cook tonight.',
                            style: text.bodyLarge?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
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

/// The app icon with ingredients floating around it, telling the story of
/// the app before any words.
class _WelcomeArt extends StatelessWidget {
  const _WelcomeArt();

  static const _foods = [
    // emoji, x, y (fractions of the box), size
    ('🍅', 0.06, 0.18, 54.0),
    ('🥚', 0.80, 0.04, 48.0),
    ('🥬', 0.95, 0.60, 56.0),
    ('🧀', 0.03, 0.74, 50.0),
    ('🍋', 0.64, 0.98, 42.0),
    ('🧄', 0.30, 0.0, 40.0),
  ];

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 280,
        height: 240,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Container(
                  width: 136,
                  height: 136,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40FF7A00),
                        blurRadius: 32,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Image.asset(
                    SnapChefLogo.iconAsset,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
              for (final (emoji, x, y, size) in _foods)
                Positioned(
                  left: x * (box.maxWidth - size),
                  top: y * (box.maxHeight - size),
                  child: Container(
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: BrandShapes.cardShadow,
                    ),
                    child: Text(
                      emoji,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: size * 0.5, height: 1.1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
