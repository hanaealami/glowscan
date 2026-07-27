import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'scan_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const pink    = Color(0xFFE91E8C);
  static const dark    = Color(0xFF1A1A2E);
  static const bgColor = Color(0xFFFFF0F6);

  String _skinType = '';
  String _budget   = '';
  final Set<String> _concerns = {};

  final _skinTypes   = ['Yağlı', 'Kuru', 'Normal'];
  final _concernList = ['Akne', 'Gözenekler', 'Kırışıklık', 'Leke', 'Kızarıklık'];
  final _budgets     = ['Ekonomik', 'Orta', 'Premium'];

  // Skin model
  Interpreter? _interpreter;
  List<String> _skinLabels = [];
  bool _modelReady  = false;
  bool _scanBusy    = false;
  String? _scanResult;

  @override
  void initState() {
    super.initState();
    _loadSkinModel();
  }

  Future<void> _loadSkinModel() async {
    try {
      final options = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(
        'assets/skin_model.tflite',
        options: options,
      );
      final raw = await rootBundle.loadString('assets/skin_labels.txt');
      _skinLabels = raw.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      debugPrint('✅ Skin model yüklendi: ${_skinLabels.length} sınıf');
      if (mounted) setState(() => _modelReady = true);
    } catch (e) {
      debugPrint('❌ Skin model yükleme hatası: $e');
      if (mounted) setState(() => _modelReady = false);
    }
  }

  Future<void> _scanFace(ImageSource source) async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: source);
    if (file == null) return;

    if (!_modelReady || _interpreter == null) {
      _toast('Model bu cihazda çalışmıyor. Cilt tipini manuel seçin.');
      return;
    }

    setState(() => _scanBusy = true);
    try {
      final bytes  = await File(file.path).readAsBytes();
      final image  = img.decodeImage(bytes);
      if (image == null) return;

      final resized = img.copyResize(image, width: 224, height: 224);

      final input = List.generate(1, (_) =>
        List.generate(224, (y) =>
          List.generate(224, (x) {
            final p = resized.getPixel(x, y);
            // EfficientNetV2 preprocessing: scale to [-1, 1]
            return [
              (p.r.toDouble() / 127.5) - 1.0,
              (p.g.toDouble() / 127.5) - 1.0,
              (p.b.toDouble() / 127.5) - 1.0,
            ];
          })
        )
      );

      // Nested list buffer — reshape() bazen run() sonrasi guncellenmez
      final output = [List<double>.filled(_skinLabels.length, 0.0)];
      _interpreter!.run(input, output);

      final scores = output[0];
      debugPrint('Skin scores: $scores');

      int best = 0;
      for (int i = 1; i < scores.length; i++) {
        if (scores[i] > scores[best]) best = i;
      }

      final detected = _skinLabels[best]; // dry / normal / oily
      final mapped   = _mapSkinLabel(detected);

      setState(() {
        _skinType   = mapped;
        _scanResult = detected;
      });
      _toast('Cilt tipi tespit edildi: $mapped');
    } finally {
      if (mounted) setState(() => _scanBusy = false);
    }
  }

  String _mapSkinLabel(String label) {
    switch (label.toLowerCase()) {
      case 'dry':    return 'Kuru';
      case 'oily':   return 'Yağlı';
      case 'normal': return 'Normal';
      // Model sadece 3 sinif biliyor (dry/normal/oily).
      // Karma ve Hassas yalnizca manuel secimle belirlenebilir.
      default:       return 'Normal';
    }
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
          'Profilini Oluştur',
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

            // ── Scan face card ─────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE91E8C), Color(0xFFFF6EB4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: pink.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cildini Tara',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Yapay zeka ile cilt tipini otomatik tespit et',
                    style: TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                  if (_scanResult != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '✓ Tespit edildi: $_skinType',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _scanButton(
                          icon: Icons.camera_alt_rounded,
                          label: 'Kamera',
                          onTap: _scanBusy ? null : () => _scanFace(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _scanButton(
                          icon: Icons.photo_library_rounded,
                          label: 'Galeri',
                          onTap: _scanBusy ? null : () => _scanFace(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  if (_scanBusy)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── Skin type ──────────────────────────────
            _sectionLabel('Cilt Tipin'),
            const SizedBox(height: 12),
            _chipGroup(_skinTypes, single: true, type: 'skin'),

            const SizedBox(height: 24),

            // ── Concerns ───────────────────────────────
            _sectionLabel('Cilt Endişelerin'),
            const SizedBox(height: 12),
            _chipGroup(_concernList, single: false, type: 'concern'),

            const SizedBox(height: 24),

            // ── Budget ─────────────────────────────────
            _sectionLabel('Bütçen'),
            const SizedBox(height: 12),
            _chipGroup(_budgets, single: true, type: 'budget'),

            const SizedBox(height: 36),

            // ── Continue button ────────────────────────
            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: (_skinType.isNotEmpty && _budget.isNotEmpty)
                    ? () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ScanScreen(
                              userSkin:  _skinType,
                              userBudget: _budget,
                              concerns:  _concerns.toList(),
                            ),
                          ),
                        );
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pink,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade200,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  elevation: 0,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Devam Et',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _scanButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white38),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: dark,
        ),
      );

  Widget _chipGroup(List<String> items, {required bool single, required String type}) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items.map((item) {
        final selected = type == 'skin'
            ? _skinType == item
            : type == 'budget'
                ? _budget == item
                : _concerns.contains(item);

        return GestureDetector(
          onTap: () => setState(() {
            if (type == 'skin') {
              _skinType = item;
            } else if (type == 'budget') {
              _budget = item;
            } else {
              if (_concerns.contains(item)) {
                _concerns.remove(item);
              } else {
                _concerns.add(item);
              }
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? pink : Colors.white,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: selected ? pink : Colors.grey.shade300),
              boxShadow: selected
                  ? [BoxShadow(color: pink.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 3))]
                  : [],
            ),
            child: Text(
              item,
              style: TextStyle(
                color: selected ? Colors.white : Colors.black87,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  void dispose() {
    _interpreter?.close();
    super.dispose();
  }
}
