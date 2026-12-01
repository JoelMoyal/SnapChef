import 'package:flutter/material.dart';

import '../../theme.dart';

/// The SnapChef app icon and the wordmark, "Snap" in ink and "Chef" in the
/// icon's orange. [size] is the wordmark's font size; the icon scales with
/// it. Side by side by default; [vertical] stacks a larger icon above the
/// wordmark, for the welcome screen.
///
/// The icon comes from `branding/generate.py`; regenerate it there rather
/// than editing the PNG.
class SnapChefLogo extends StatelessWidget {
  const SnapChefLogo({super.key, this.size = 32, this.vertical = false});

  static const iconAsset = 'assets/branding/snapchef_icon.png';

  final double size;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final iconSize = size * (vertical ? 2.6 : 1.5);
    final icon = DecoratedBox(
      // A soft orange shadow under the icon, with the icon's corner radius.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(iconSize * 185 / 1024),
        boxShadow: [
          BoxShadow(
            color: BrandColors.wordmarkOrange.withValues(alpha: 0.28),
            blurRadius: iconSize * 0.2,
            offset: Offset(0, iconSize * 0.08),
          ),
        ],
      ),
      child: Image.asset(
        iconAsset,
        width: iconSize,
        height: iconSize,
        filterQuality: FilterQuality.medium,
      ),
    );
    final wordmark = Text.rich(
      const TextSpan(
        children: [
          TextSpan(text: 'Snap'),
          TextSpan(
            text: 'Chef',
            style: TextStyle(color: BrandColors.wordmarkOrange),
          ),
        ],
      ),
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.03 * size,
        height: 1.1,
        color: BrandColors.ink,
      ),
    );
    return Semantics(
      label: 'SnapChef',
      excludeSemantics: true,
      child: Flex(
        direction: vertical ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          SizedBox.square(dimension: size * (vertical ? 0.5 : 0.3)),
          wordmark,
        ],
      ),
    );
  }
}
