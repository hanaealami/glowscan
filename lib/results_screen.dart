import 'package:flutter/material.dart';
import 'product_engine.dart';

class ResultsScreen extends StatelessWidget {
  final Map<String, dynamic> product;
  final String userSkin;
  final String userBudget;

  const ResultsScreen({
    super.key,
    required this.product,
    required this.userSkin,
    required this.userBudget,
  });

  static const pink  = Color(0xFFE91E8C);
  static const dark  = Color(0xFF1A1A2E);
  static const green = Color(0xFF22C55E);
  static const amber = Color(0xFFF59E0B);
  static const red   = Color(0xFFEF4444);
  static const bg    = Color(0xFFFFF0F6);

  Color _labelColor(String label) {
    final l = label.toLowerCase();
    if (l.contains('beneficial')) return green;
    if (l.contains('harmful'))    return red;
    return amber;
  }

  String _labelTR(String label) {
    final l = label.toLowerCase();
    if (l.contains('beneficial')) return 'Faydalı';
    if (l.contains('harmful'))    return 'Zararlı';
    return 'Nötr';
  }

  @override
  Widget build(BuildContext context) {
    final score = ProductEngine.personalScore(
      product:    product,
      userSkin:   userSkin,
      userBudget: userBudget,
    );

    final stats      = product['stats'] ?? {};
    final int beneficial = stats['beneficial'] ?? 0;
    final int neutral    = stats['neutral']    ?? 0;
    final int harmful    = stats['harmful']    ?? 0;
    final List ingredients = product['ingredients'] ?? [];

    final alternatives = ProductEngine.alternatives(
      currentId:  product['id'],
      category:   product['category'] ?? '',
      userSkin:   userSkin,
      userBudget: userBudget,
    );

    final scoreColor = score >= 70 ? green : score >= 40 ? amber : red;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text(
          'Sonuç',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: dark,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Product header ──────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['product_name'] ?? '',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: dark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product['brand'] ?? ''} · ${product['category'] ?? ''}',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                  ),
                  if ((product['barcode'] ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.barcode_reader, size: 14, color: Colors.grey.shade400),
                        const SizedBox(width: 5),
                        Text(
                          product['barcode'],
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade400,
                            letterSpacing: 1.2,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Score ring ──────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 140,
                        height: 140,
                        child: CircularProgressIndicator(
                          value: score / 100,
                          strokeWidth: 12,
                          backgroundColor: Colors.grey.shade100,
                          valueColor: AlwaysStoppedAnimation(scoreColor),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            score.toStringAsFixed(0),
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.bold,
                              color: scoreColor,
                            ),
                          ),
                          Text(
                            'Uyum',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _statBox('Faydalı', beneficial, green),
                      _statBox('Nötr',    neutral,    amber),
                      _statBox('Zararlı', harmful,    red),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── Ingredients ─────────────────────────────
            const Text(
              'İçerikler',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: dark),
            ),
            const SizedBox(height: 12),

            ...ingredients.map((ing) {
              final color = _labelColor(ing['label'] ?? '');
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border(left: BorderSide(color: color, width: 4)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ing['name'] ?? '',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: dark,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _labelTR(ing['label'] ?? ''),
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      ing['reason'] ?? '',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              );
            }),

            // ── Alternatives ────────────────────────────
            if (alternatives.isNotEmpty) ...[
              const SizedBox(height: 28),
              const Text(
                'Daha İyi Alternatifler',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: dark),
              ),
              const SizedBox(height: 12),
              ...alternatives.map((alt) {
                final altScore = (alt['score'] as double);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: pink.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.star_rounded, color: pink, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              alt['product_name'] ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: dark,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              alt['brand'] ?? '',
                              style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: pink.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${altScore.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: pink,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String label, int count, Color color) {
    return Column(
      children: [
        Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: dark),
        ),
      ],
    );
  }
}
