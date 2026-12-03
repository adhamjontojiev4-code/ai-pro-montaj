import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const AIProMontajApp());

class AIProMontajApp extends StatelessWidget {
  const AIProMontajApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Pro Montajyor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F1115),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFFB300),
          secondary: Color(0xFFFF8F00),
        ),
      ),
      home: const StudioHomePage(),
    );
  }
}

class StudioHomePage extends StatefulWidget {
  const StudioHomePage({super.key});

  @override
  State<StudioHomePage> createState() => _StudioHomePageState();
}

class _StudioHomePageState extends State<StudioHomePage> {
  final TextEditingController _apiController = TextEditingController();
  String? _videoPath;
  String? _videoName;
  bool _isShorts = false;
  bool _isLoading = false;
  String _statusText = 'Tayyor. Video tanlang va montajni boshlang.';
  String _reportText = '';

  @override
  void dispose() {
    _apiController.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result != null && result.files.single.path != null) {
      setState(() {
        _videoPath = result.files.single.path;
        _videoName = result.files.single.name;
        _statusText = 'Video tanlandi: $_videoName';
      });
    }
  }

  Future<void> _startAnalysis() async {
    final apiKey = _apiController.text.trim();
    if (apiKey.isEmpty || _videoPath == null) {
      setState(() => _statusText = '❌ Iltimos, API kalitni kiriting va video tanlang!');
      return;
    }

    setState(() {
      _isLoading = true;
      _statusText = '🧠 AI Rejissyor videoni tahlil qilmoqda...';
      _reportText = '';
    });

    try {
      final file = File(_videoPath!);
      final sizeMb = (await file.length()) / (1024 * 1024);
      final formatName = _isShorts ? '9:16 (YouTube Shorts)' : '16:9 (YouTube Long)';

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=$apiKey',
      );

      final prompt = '''
Sen millionlik YouTube kanallari uchun ishlaydigan TOP Pro-Montajyor va Retention ekspertisan.
Foydalanuvchi "$_videoName" (${sizeMb.toStringAsFixed(1)} MB) videosini "$formatName" formatida montaj qilmoqchi.
O'zbek tilida aniq, professional montaj rejasi tuzib ber:
1. Birinchi 3 soniya (Hook) qanday bo'lishi kerak.
2. Qanday kesish (Jump-cut), Speed-Ramp va Impact Zoom/Flash effektlari qo'llanishi kerak.
3. Qaysi SFX ovozlar (Vine Boom, Whoosh, Riser) va rang koreksiyasi (HDR) eng yaxshi retention beradi.
''';

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? 'Javob topilmadi.';
        setState(() {
          _statusText = '✅ AI Rejissyor tahlili tayyor!';
          _reportText = text;
        });
      } else {
        setState(() {
          _statusText = '❌ Xatolik (${response.statusCode}): ${response.body}';
        });
      }
    } catch (e) {
      setState(() => _statusText = '❌ Xatolik: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🎬 AI Pro Montajyor v1.0', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF181B22),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _apiController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: '🔑 Gemini API Kaliti',
                hintText: 'AIzaSy...',
                filled: true,
                fillColor: const Color(0xFF1A1E26),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => _isShorts = false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: !_isShorts ? const Color(0xFFFFB300) : const Color(0xFF252A34),
                      foregroundColor: !_isShorts ? Colors.black : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('16:9 Long', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => _isShorts = true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isShorts ? const Color(0xFFFFB300) : const Color(0xFF252A34),
                      foregroundColor: _isShorts ? Colors.black : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('9:16 Shorts', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _pickVideo,
              icon: const Icon(Icons.video_library),
              label: Text(_videoName ?? '📹 Galereyadan video tanlash'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: const Color(0xFF252A34),
                foregroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isLoading ? null : _startAnalysis,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                backgroundColor: const Color(0xFFFFB300),
                foregroundColor: Colors.black,
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.5),
                    )
                  : const Text('🚀 PRO MONTAJNI BOSHLASH', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
            Text(_statusText, style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w500)),
            if (_reportText.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1E26),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color.fromRGBO(255, 193, 7, 0.4)),
                ),
                child: Text(_reportText, style: const TextStyle(fontSize: 14, height: 1.5)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
