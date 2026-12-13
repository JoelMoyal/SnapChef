import 'package:flutter/material.dart';

import '../../theme.dart';

/// The SnapChef app icon next to the wordmark, as on the brand sheet. [size]
/// is the wordmark's font size; the icon scales with it.
///
/// The icon comes from `branding/generate.py`; regenerate it there rather
/// than editing the PNG.
class SnapChefLogo extends StatelessWidget {
  const SnapChefLogo({super.key, this.size = 32, this.showIcon = true});

  static const iconAsset = 'assets/branding/snapchef_icon.png';

  final double size;

  /// False for the wordmark alone, where the icon is already shown nearby.
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'SnapChef',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Image.asset(
              iconAsset,
              width: size * 1.5,
              height: size * 1.5,
              filterQuality: FilterQuality.medium,
            ),
            SizedBox(width: size * 0.3),
          ],
          Text(
            'SnapChef',
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: BrandColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
