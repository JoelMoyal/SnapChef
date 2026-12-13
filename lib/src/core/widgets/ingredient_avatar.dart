import 'package:flutter/material.dart';

import '../../theme.dart';
import '../models/ingredient.dart';

/// A small rounded tile with a food emoji for an ingredient, so a list of
/// ingredients reads at a glance. Names without a match get their first
/// letter instead, so every row keeps the same rhythm.
class IngredientAvatar extends StatelessWidget {
  const IngredientAvatar({super.key, required this.name, this.size = 40});

  final String name;
  final double size;

  /// The emoji for [name], or null when none fits. Matches whole words of
  /// the ingredient's key, last word first, so "cherry tomatoes" and
  /// "tomato paste" both find the tomato.
  static String? emojiFor(String name) {
    final key = Ingredient.keyFor(name);
    if (key.isEmpty) return null;
    final direct = _emoji[key];
    if (direct != null) return direct;
    final words = key.split(' ');
    for (final word in words.reversed) {
      final match = _emoji[word];
      if (match != null) return match;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final emoji = emojiFor(name);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: emoji == null ? BrandColors.orangeSoft : BrandColors.soft,
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Text(
          emoji ?? initial,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: emoji == null ? size * 0.42 : size * 0.52,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: BrandColors.orangeText,
          ),
        ),
      ),
    );
  }
}

/// Keys as [Ingredient.keyFor] makes them: lower case, last word singular
/// ("tomatoes" → "tomato", "berries" → "berri").
const _emoji = <String, String>{
  // Vegetables
  'tomato': '🍅',
  'spinach': '🥬',
  'lettuce': '🥬',
  'cabbage': '🥬',
  'kale': '🥬',
  'bok choy': '🥬',
  'broccoli': '🥦',
  'cauliflower': '🥦',
  'carrot': '🥕',
  'potato': '🥔',
  'sweet potato': '🍠',
  'onion': '🧅',
  'shallot': '🧅',
  'garlic': '🧄',
  'pepper': '🫑',
  'bell pepper': '🫑',
  'black pepper': '🧂',
  'chili': '🌶️',
  'chilli': '🌶️',
  'jalapeno': '🌶️',
  'cucumber': '🥒',
  'zucchini': '🥒',
  'eggplant': '🍆',
  'aubergine': '🍆',
  'corn': '🌽',
  'mushroom': '🍄',
  'avocado': '🥑',
  'pea': '🫛',
  'bean': '🫘',
  'chickpea': '🫘',
  'lentil': '🫘',
  'ginger': '🫚',
  'olive': '🫒',
  'herb': '🌿',
  'basil': '🌿',
  'parsley': '🌿',
  'cilantro': '🌿',
  'coriander': '🌿',
  'mint': '🌿',
  // Fruit
  'apple': '🍎',
  'banana': '🍌',
  'lemon': '🍋',
  'lime': '🍋',
  'orange': '🍊',
  'strawberri': '🍓',
  'berri': '🫐',
  'blueberri': '🫐',
  'grape': '🍇',
  'cherri': '🍒',
  'peach': '🍑',
  'pear': '🍐',
  'pineapple': '🍍',
  'mango': '🥭',
  'melon': '🍈',
  'watermelon': '🍉',
  'kiwi': '🥝',
  'coconut': '🥥',
  // Dairy and eggs
  'egg': '🥚',
  'cheese': '🧀',
  'parmesan': '🧀',
  'mozzarella': '🧀',
  'feta': '🧀',
  'cheddar': '🧀',
  'milk': '🥛',
  'cream': '🥛',
  'yogurt': '🥛',
  'yoghurt': '🥛',
  'butter': '🧈',
  // Protein
  'chicken': '🍗',
  'turkey': '🍗',
  'beef': '🥩',
  'steak': '🥩',
  'pork': '🥩',
  'lamb': '🥩',
  'bacon': '🥓',
  'ham': '🥓',
  'sausage': '🌭',
  'fish': '🐟',
  'salmon': '🐟',
  'tuna': '🐟',
  'cod': '🐟',
  'shrimp': '🦐',
  'prawn': '🦐',
  // Grains and pantry
  'rice': '🍚',
  'pasta': '🍝',
  'spaghetti': '🍝',
  'noodle': '🍜',
  'bread': '🍞',
  'tortilla': '🫓',
  'flour': '🌾',
  'oat': '🌾',
  'sugar': '🍬',
  'honey': '🍯',
  'salt': '🧂',
  'oil': '🫒',
  'olive oil': '🫒',
  'nut': '🥜',
  'peanut': '🥜',
  'almond': '🥜',
  'chocolate': '🍫',
  'water': '💧',
  'wine': '🍷',
};
