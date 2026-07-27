import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'product_engine.dart';
import 'results_screen.dart';

class ScanScreen extends StatefulWidget {
  final String userSkin;
  final String userBudget;
  final List<String> concerns;

  const ScanScreen({
    super.key,
    required this.userSkin,
    required this.userBudget,
    required this.concerns,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  static const pink = Color(0xFFE91E8C);
  static const dark = Color(0xFF1A1A2E);
  static const bgColor = Color(0xFFFFF0F6);

  final _searchController = TextEditingController();
  final _picker = ImagePicker();

  Interpreter? _interpreter;
  List<String> _labels = [];
  bool _modelReady = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadModel();
  }

  Future<void> _loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/model.tflite');
      final raw = await rootBundle.loadString('assets/labels.txt');
      _labels = raw
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      debugPrint('✅ Model yüklendi: ${_labels.length} sınıf');
      if (mounted) setState(() => _modelReady = true);
    } catch (e) {
      debugPrint('❌ Model yükleme hatası: $e');
      if (mounted) setState(() => _modelReady = false);
    }
  }

  Future<void> _scanPhoto(ImageSource source) async {
    final XFile? file = await _picker.pickImage(source: source);
    if (file == null) return;

    if (!_modelReady || _interpreter == null) {
      _toast(
          'Fotoğraf alındı, ancak tanıma bu cihazda kullanılamıyor. Arama kutusunu deneyin.');
      return;
    }

    setState(() => _busy = true);
    try {
      final bytes = await File(file.path).readAsBytes();
      final image = img.decodeImage(bytes);
      if (image == null) return;

      final resized = img.copyResize(image, width: 224, height: 224);

      final input = List.generate(
          1,
          (_) => List.generate(
              224,
              (y) => List.generate(224, (x) {
                    final p = resized.getPixel(x, y);
                    // EfficientNet preprocessing: [0,255] -> [-1,1]
                    return [
                      (p.r.toDouble() / 127.5) - 1.0,
                      (p.g.toDouble() / 127.5) - 1.0,
                      (p.b.toDouble() / 127.5) - 1.0,
                    ];
                  })));

      final output = [List<double>.filled(_labels.length, 0.0)];
      _interpreter!.run(input, output);
      debugPrint('Product scores: ${output[0]}');

      final scores = output[0];
      int best = 0;
      for (int i = 1; i < scores.length; i++) {
        if (scores[i] > scores[best]) best = i;
      }

      final productId = _labels[best];
      final product = ProductEngine.getById(productId);

      if (product != null && mounted) {
        _openResults(product);
      } else {
        _toast('Ürün tanınamadı');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _search() {
    final q = _searchController.text.trim();
    if (q.isEmpty) return;

    // Internal code e.g. P01
    if (RegExp(r'^[Pp]\d{1,2}$').hasMatch(q)) {
      final p = ProductEngine.getById(q);
      if (p != null) {
        _openResults(p);
        return;
      }
    }

    // 13-digit barcode
    if (RegExp(r'^\d{12,13}$').hasMatch(q)) {
      final p = ProductEngine.getByBarcode(q);
      if (p != null) {
        _openResults(p);
        return;
      }
    }

    final results = ProductEngine.searchByName(q);
    if (results.isNotEmpty) {
      _openResults(results.first);
    } else {
      _toast('Ürün bulunamadı');
    }
  }

  void _openResults(Map<String, dynamic> product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          product: product,
          userSkin: widget.userSkin,
          userBudget: widget.userBudget,
        ),
      ),
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: pink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Tara veya Ara',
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
            // ── Skin info chip ──────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: pink.withOpacity(0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_rounded, color: pink, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    '${widget.userSkin} cilt · ${widget.userBudget}',
                    style: const TextStyle(
                      color: pink,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Scan card ───────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: pink.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.camera_alt_rounded,
                        size: 34, color: pink),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Ürünü Tanı',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: dark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ürünü kamerayla tara veya galeriden seç',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black45),
                  ),
                  const SizedBox(height: 20),

                  // Camera button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed:
                          _busy ? null : () => _scanPhoto(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text('Fotoğraf Çek'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Gallery button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed:
                          _busy ? null : () => _scanPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text('Galeriden Seç'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: pink,
                        side: const BorderSide(color: pink, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),

                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: CircularProgressIndicator(color: pink),
                    ),

                  if (!_modelReady)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Tanıma bu cihazda sınırlı olabilir.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.grey.shade400, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── Divider ─────────────────────────────────
            Row(
              children: [
                Expanded(child: Divider(color: Colors.grey.shade200)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text('ya da',
                      style:
                          TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                ),
                Expanded(child: Divider(color: Colors.grey.shade200)),
              ],
            ),

            const SizedBox(height: 28),

            // ── Search ──────────────────────────────────
            const Text(
              'Ürün Ara',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: dark),
            ),
            const SizedBox(height: 6),
            Text(
              'Ürün adı, barkod numarası veya kod gir',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      hintText: 'CeraVe, 3606000594869, P01...',
                      hintStyle: TextStyle(color: Colors.grey.shade400),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: pink, width: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: pink,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: IconButton(
                    onPressed: _search,
                    icon: const Icon(Icons.search_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _interpreter?.close();
    _searchController.dispose();
    super.dispose();
  }
}
