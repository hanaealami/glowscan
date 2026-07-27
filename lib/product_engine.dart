import 'dart:convert';
import 'package:flutter/services.dart';

class ProductEngine {
  static Map<String, dynamic> _products = {};

  // Load products.json once at startup
  static Future<void> init() async {
    final String jsonStr = await rootBundle.loadString('assets/products.json');
    _products = json.decode(jsonStr);
  }

  // Get a product by its code (P01, P02 ... P30)
  static Map<String, dynamic>? getById(String id) {
    final key = id.toUpperCase().trim();
    if (_products.containsKey(key)) {
      return {'id': key, ..._products[key]};
    }
    return null;
  }

  // Search by product name, brand, or barcode
  static List<Map<String, dynamic>> searchByName(String query) {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return [];

    final List<Map<String, dynamic>> results = [];
    _products.forEach((id, p) {
      final name    = (p['product_name'] ?? '').toString().toLowerCase();
      final brand   = (p['brand'] ?? '').toString().toLowerCase();
      final barcode = (p['barcode'] ?? '').toString();
      if (name.contains(q) || brand.contains(q) || barcode == q) {
        results.add({'id': id, ...p});
      }
    });
    return results;
  }

  // Lookup by exact barcode
  static Map<String, dynamic>? getByBarcode(String barcode) {
    final b = barcode.trim();
    for (final entry in _products.entries) {
      if ((entry.value['barcode'] ?? '') == b) {
        return {'id': entry.key, ...entry.value as Map<String, dynamic>};
      }
    }
    return null;
  }

  // All products as a list
  static List<Map<String, dynamic>> allProducts() {
    return _products.entries
        .map((e) => {'id': e.key, ...e.value as Map<String, dynamic>})
        .toList();
  }

  // Match score using YOUR report formula:
  // Score = (Beneficial - Harmful) / Total * 100
  static double baseScore(Map<String, dynamic> product) {
    final stats = product['stats'];
    if (stats == null) return 0;
    final int b = stats['beneficial'] ?? 0;
    final int h = stats['harmful'] ?? 0;
    final int t = stats['total'] ?? 0;
    if (t == 0) return 0;
    final raw = (b - h) / t * 100;
    return raw.clamp(0, 100).toDouble();
  }

  // Personalised score: base + skin-type match + budget match
  static double personalScore({
    required Map<String, dynamic> product,
    required String userSkin,
    required String userBudget,
  }) {
    // Ingredient component (your formula) -> 0..1
    final ingredient = baseScore(product) / 100.0;

    // Skin match -> 0..1
    final productSkin = (product['skin_type'] ?? '').toString().toLowerCase();
    final skinMatch = (productSkin.contains(userSkin.toLowerCase()) ||
            productSkin.contains('all'))
        ? 1.0
        : 0.4;

    // Budget match -> 0..1
    final productBudget =
        (product['price_tier'] ?? '').toString().toLowerCase();
    final budgetMatch =
        productBudget.contains(userBudget.toLowerCase()) ? 1.0 : 0.6;

    // Weighted (report: 0.45 skin, 0.40 ingredients, 0.15 budget)
    final score =
        (0.45 * skinMatch) + (0.40 * ingredient) + (0.15 * budgetMatch);
    return (score * 100).clamp(0, 100).toDouble();
  }

  // Suggest better alternatives in the same category
  static List<Map<String, dynamic>> alternatives({
    required String currentId,
    required String category,
    required String userSkin,
    required String userBudget,
  }) {
    final List<Map<String, dynamic>> alts = [];
    _products.forEach((id, p) {
      if (id != currentId && p['category'] == category) {
        final score = personalScore(
          product: {'id': id, ...p},
          userSkin: userSkin,
          userBudget: userBudget,
        );
        alts.add({'id': id, 'score': score, ...p});
      }
    });
    alts.sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
    return alts.take(3).toList();
  }
}
