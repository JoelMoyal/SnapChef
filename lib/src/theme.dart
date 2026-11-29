import 'package:flutter/material.dart';

/// SnapChef orange, taken from the app icon.
const snapChefOrange = Color(0xFFF1763D);

/// Shared app theme. Keep visual choices here so every screen looks consistent.
final ThemeData snapChefTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: snapChefOrange),
);
