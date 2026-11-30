import 'package:flutter/material.dart';

import '../../theme.dart';

/// Whether this part of the app should look like iOS.
bool useCupertino(BuildContext context) =>
    isCupertino(Theme.of(context).platform);

/// [material] on Android, the SF Symbols-style [cupertino] icon on iOS.
IconData adaptiveIcon(
  BuildContext context,
  IconData material,
  IconData cupertino,
) => useCupertino(context) ? cupertino : material;
