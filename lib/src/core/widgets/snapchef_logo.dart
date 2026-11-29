import 'package:flutter/material.dart';

/// The SnapChef icon (by Hetal, `assets/images/snapchef_icon.png`) next to
/// the wordmark. [size] is the wordmark's font size; the icon scales with it.
class SnapChefLogo extends StatelessWidget {
  const SnapChefLogo({super.key, this.size = 32});

  static const iconAsset = 'assets/images/snapchef_icon.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
      color: colors.onSurface,
    );
    return Semantics(
      label: 'SnapChef',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(iconAsset, height: size * 1.5, fit: BoxFit.contain),
          SizedBox(width: size * 0.3),
          Text.rich(
            TextSpan(
              text: 'Snap',
              style: style,
              children: [
                TextSpan(
                  text: 'Chef',
                  style: TextStyle(color: colors.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
