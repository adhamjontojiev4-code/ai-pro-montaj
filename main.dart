import 'dart:convert';
import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

void main() => runApp(const AIProMontajApp());

class AIProMontajApp extends StatelessWidget {
  const AIProMontajApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Pro Studio v3.5',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0B0E),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFFFFB300),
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
  final TextEditingController _overlayTextController = TextEditingController();
  VideoPlayerController? _videoController;

  String? _videoPath;
  String? _videoName;
  bool _isShorts = true;
  bool _isBusy = false;
  bool _isApiSaved = false;
  bool _proSharpenZoom = false;
  int _activeTab = 0;

  double _speed = 1.0;
  double _currentPos = 0.0;
  double _videoDuration = 1.0;
  RangeValues _trimRange = const RangeValues(0.0, 1.0);

  String _selectedFilter = 'Original';
  String _selectedTemplate = 'Phonk / Viral Edit';
  String _overlayText = '';
  final Set<String> _selectedEffects = {'Impact Zoom', 'Motion Blur'};

  String _statusText = 'Studio v3.5 tayyor! Video yuklang va AI AVTO bosing.';
  String _reportText = '';

  final List<String> _templates = [
    'Phonk / Viral Edit',
    'YouTube Gaming Montage',
    'Retention Shorts (CapCut)',
    'Cinematic VN Style',
    'Blurrr Smooth Velocity',
  ];

  final List<String> _effects = [
    'Impact Zoom',
    'Motion Blur',
    'Camera Shake',
    'Flash Transition',
    'HDR Color Grade',
    'Speed Ramp',
    'Vine Boom + Whoosh SFX',
    'Glow / Neon Edge',
  ];

  final Map<String, ColorFilter> _filters = {
    'Original': const ColorFilter.mode(Colors.transparent, BlendMode.dst),
    'HDR Pro': const ColorFilter.matrix([
      1.25, 0, 0, 0, -15,
      0, 1.25, 0, 0, -15,
      0, 0, 1.25, 0, -15,
      0, 0, 0, 1, 0,
    ]),
    'Phonk Neon': const ColorFilter.matrix([
      1.3, 0, 0.2, 0, 0,
      0, 0.9, 0.1, 0, 0,
      0.2, 0, 1.4, 0, 10,
      0, 0, 0, 1, 0,
    ]),
    'Qora-oq': const ColorFilter.matrix([
      0.33, 0.33, 0.33, 0, 0,
      0.33, 0.33, 0.33, 0, 0,
      0.33, 0.33, 0.33, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    'Issiq (Warm)': const ColorFilter.matrix([
      1.2, 0, 0, 0, 10,
      0, 1.05, 0, 0, 5,
      0, 0, 0.85, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    'Sovuq (Cold)': const ColorFilter.matrix([
      0.85, 0, 0, 0, 0,
      0, 1.0, 0, 0, 5,
      0, 0, 1.25, 0, 15,
      0, 0, 0, 1, 0,
    ]),
  };

  @override
  void initState() {
    super.initState();
    _loadApiKey();
  }

  Future<void> _loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final savedKey = prefs.getString('gemini_api_key') ?? '';
    if (savedKey.isNotEmpty) {
      setState(() {
        _apiController.text = savedKey;
        _isApiSaved = true;
      });
    }
  }

  Future<void> _saveApiKey() async {
    final key = _apiController.text.trim();
    if (key.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_api_key', key);
    setState(() {
      _isApiSaved = true;
      _statusText = '✅ API kalit xotirada saqlandi!';
    });
  }

  @override
  void dispose() {
    _apiController.dispose();
    _overlayTextController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final video = await picker.pickVideo(source: ImageSource.gallery);
    if (video != null) {
      await _videoController?.dispose();
      final controller = VideoPlayerController.file(File(video.path));
      await controller.initialize();
      await controller.setPlaybackSpeed(_speed);

      final dur = controller.value.duration.inMilliseconds.toDouble();
      final safeDur = dur > 0 ? dur : 1000.0;

      controller.addListener(() {
        if (!mounted) return;
        final pos = controller.value.position.inMilliseconds.toDouble();
        if (pos >= _trimRange.end && controller.value.isPlaying) {
          controller.seekTo(Duration(milliseconds: _trimRange.start.toInt()));
        }
        setState(() {
          _currentPos = pos.clamp(0.0, _videoDuration);
        });
      });

      setState(() {
        _videoPath = video.path;
        _videoName = video.name;
        _videoController = controller;
        _videoDuration = safeDur;
        _currentPos = 0.0;
        _trimRange = RangeValues(0.0, safeDur);
        _statusText = '📹 Video yuklandi: $_videoName';
      });
    }
  }

  Future<void> _setSpeed(double newSpeed) async {
    setState(() => _speed = newSpeed);
    if (_videoController != null && _videoController!.value.isInitialized) {
      await _videoController!.setPlaybackSpeed(newSpeed);
    }
  }

  String _formatMs(double ms) {
    final totalSec = (ms / 1000).floor();
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _buildAtempoFilter(double speed) {
    if (speed < 0.5) {
      return 'atempo=0.5,atempo=${(speed / 0.5).toStringAsFixed(2)}';
    } else if (speed > 2.0) {
      return 'atempo=2.0,atempo=${(speed / 2.0).toStringAsFixed(2)}';
    }
    return 'atempo=${speed.toStringAsFixed(2)}';
  }

  Future<List>> _extractFramesForAI() async {
    final dir = await getTemporaryDirectory();
    final totalSec = _videoDuration / 1000.0;
    final fractions = [0.15, 0.40, 0.65, 0.85];
    final List> parts = [];

    for (int i = 0; i < fractions.length; i++) {
      final sec = (totalSec * fractions[i]).toStringAsFixed(2);
      final framePath = '${dir.path}/ai_frame_$i.jpg';
      await FFmpegKit.execute(
        '-y -ss $sec -i "$_videoPath" -frames:v 1 -vf "scale=320:-1" -q:v 6 "$framePath"',
      );
      final f = File(framePath);
      if (await f.exists()) {
        final bytes = await f.readAsBytes();
        parts.add({
          'inline_data': {
            'mime_type': 'image/jpeg',
            'data': base64Encode(bytes),
          }
        });
      }
    }
    return parts;
  }

  Future<void> _runAIAutoMontaj() async {
    final apiKey = _apiController.text.trim();
    if (apiKey.isEmpty) {
      setState(() => _statusText = '❌ Avval tepadagi 🔑 tugmadan API kalitni saqlang!');
      _showApiDialog();
      return;
    }
    if (_videoPath == null) {
      setState(() => _statusText = '❌ Avval galereyadan video tanlang!');
      return;
    }

    setState(() {
      _isBusy = true;
      _statusText = '📸 1/3: Videodan kadrlar olinmoqda...';
      _reportText = '';
    });

    try {
      final frameParts = await _extractFramesForAI();
      setState(() => _statusText = '🧠 2/3: AI videoni ko\'rib tahlil qilmoqda...');

      final totalSec = (_videoDuration / 1000.0).toStringAsFixed(1);
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=$apiKey',
      );

      final prompt = '''
Sen YouTube Shorts va Reels uchun eng zo'r Pro Video Montajyorsan.
Senga "$totalSec" soniyalik videoning 4 ta kadri (15%, 40%, 65%, 85% vaqtlardan) yuborildi.
Shablon: "$_selectedTemplate".

Kadrlar asosida videoni odamlar oxirigacha ko'rishi uchun eng zo'r montaj parametrlarini tanla va FAQAT mana bu JSON formatida javob ber (boshqa hech narsa yozma):
{
  "start_sec": 0.0,
  "end_sec": $totalSec,
  "speed": 1.15,
  "filter": "HDR Pro",
  "pro_zoom": true,
  "summary": "O'zbek tilida nima ko'rganing va nima uchun shu montajni tanlaganing haqida qisqa tahlil"
}
Qoidalar:
- "filter" faqat shulardan biri bo'lsin: "Original", "HDR Pro", "Phonk Neon", "Qora-oq", "Issiq (Warm)", "Sovuq (Cold)".
- "speed" 0.75 dan 1.5 gacha bo'lsin.
- "start_sec" va "end_sec" 0 dan $totalSec gacha bo'lsin (kamida 3 soniya farq bilan).
''';

      final List> allParts = [
        {'text': prompt},
        ...frameParts,
      ];

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {'parts': allParts}
          ]
        }),
      );

      if (response.statusCode != 200) {
        setState(() => _statusText = '❌ AI Xatolik (${response.statusCode}): ${response.body}');
        return;
      }

      final data = jsonDecode(response.body);
      String rawText = data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '';

      final startIdx = rawText.indexOf('{');
      final endIdx = rawText.lastIndexOf('}');
      if (startIdx != -1 && endIdx != -1 && endIdx > startIdx) {
        final jsonStr = rawText.substring(startIdx, endIdx + 1);
        final plan = jsonDecode(jsonStr);

        final maxSec = _videoDuration / 1000.0;
        double sSec = (plan['start_sec'] is num) ? (plan['start_sec'] as num).toDouble() : 0.0;
        double eSec = (plan['end_sec'] is num) ? (plan['end_sec'] as num).toDouble() : maxSec;
        double spd = (plan['speed'] is num) ? (plan['speed'] as num).toDouble() : 1.1;
        String flt = plan['filter']?.toString() ?? 'HDR Pro';
        bool zoom = plan['pro_zoom'] == true;
        String summary = plan['summary']?.toString() ?? 'AI tahlili yakunlandi.';

        sSec = sSec.clamp(0.0, maxSec);
        eSec = eSec.clamp(sSec + 1.0, maxSec);
        if (eSec > maxSec) eSec = maxSec;
        spd = spd.clamp(0.5, 2.5);
        if (!_filters.containsKey(flt)) flt = 'HDR Pro';

        await _setSpeed(spd);
        setState(() {
          _trimRange = RangeValues(sSec * 1000, eSec * 1000);
          _selectedFilter = flt;
          _proSharpenZoom = zoom;
          _reportText = '🎯 AI Avto-Montaj Tahlili:\n$summary\n\n'
              '✂️ Kesish: ${_formatMs(sSec * 1000)} — ${_formatMs(eSec * 1000)}\n'
              '⚡ Tezlik: ${spd.toStringAsFixed(2)}x\n'
              '🎨 Filtr: $flt\n'
              '🔍 Pro Zoom + Sharpen: ${zoom ? "Yoqilgan" : "O\'chirilgan"}';
        });

        setState(() => _statusText = '⚙️ 3/3: FFmpeg tayyor videoni eksport qilmoqda...');
        await _exportVideoInternal();
      } else {
        setState(() {
          _statusText = '✅ AI javobi olindi (qo\'lda EXPORT bosing).';
          _reportText = rawText;
        });
      }
    } catch (e) {
      setState(() => _statusText = '❌ Xatolik: $e');
    } finally {
      setState(() => _isBusy = false);
    }
  }

  Future<void> _exportVideo() async {
    if (_videoPath == null) {
      setState(() => _statusText = '❌ Eksport qilish uchun avval video tanlang!');
      return;
    }
    setState(() {
      _isBusy = true;
      _statusText = '⚙️ FFmpeg videoni montaj qilmoqda...';
    });
    try {
      await _exportVideoInternal();
    } finally {
      setState(() => _isBusy = false);
    }
  }

  Future<void> _exportVideoInternal() async {
    try {
      final dir = await getTemporaryDirectory();
      final outPath = '${dir.path}/AI_Pro_${DateTime.now().millisecondsSinceEpoch}.mp4';

      final startSec = (_trimRange.start / 1000.0).toStringAsFixed(2);
      final durationSec = ((_trimRange.end - _trimRange.start) / 1000.0).toStringAsFixed(2);

      final List<String> vFilters = [];
      if (_speed != 1.0) {
        vFilters.add('setpts=PTS/${_speed.toStringAsFixed(2)}');
      }
      if (_proSharpenZoom) {
        vFilters.add('crop=iw*0.92:ih*0.92,unsharp=5:5:0.8:5:5:0.0');
      }
      if (_selectedFilter == 'HDR Pro') {
        vFilters.add('eq=contrast=1.2:saturation=1.3');
      } else if (_selectedFilter == 'Phonk Neon') {
        vFilters.add('eq=contrast=1.25:saturation=1.5:gamma_b=1.2');
      } else if (_selectedFilter == 'Qora-oq') {
        vFilters.add('hue=s=0');
      } else if (_selectedFilter == 'Issiq (Warm)') {
        vFilters.add('eq=gamma_r=1.15:gamma_b=0.85');
      } else if (_selectedFilter == 'Sovuq (Cold)') {
        vFilters.add('eq=gamma_b=1.2:gamma_r=0.85');
      }

      final vfArg = vFilters.isNotEmpty ? '-vf "${vFilters.join(',')}"' : '';
      final afArg = _speed != 1.0 ? '-af "${_buildAtempoFilter(_speed)}"' : '';

      final cmd = '-y -ss $startSec -t $durationSec -i "$_videoPath" $vfArg $afArg -q:v 4 "$outPath"';

      final session = await FFmpegKit.execute(cmd);
      final returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        await Gal.putVideo(outPath);
        setState(() {
          _statusText = '✅ TAYYOR! Pro-montaj qilingan video Galereyaga saqlandi!';
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🎉 Tayyor video Galereyaga saqlandi!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        final logs = await session.getOutput();
        setState(() {
          _statusText = '❌ FFmpeg xatoligi: ${logs?.substring(0, logs.length > 140 ? 140 : logs.length)}';
        });
      }
    } catch (e) {
      setState(() => _statusText = '❌ Eksport xatoligi: $e');
    }
  }

  void _showApiDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151821),
        title: const Text('🔑 Gemini API Kaliti'),
        content: TextField(
          controller: _apiController,
          decoration: const InputDecoration(
            hintText: 'API kalitni shu yerga qo\'ying...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bekor qilish'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _saveApiKey();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: Colors.black,
            ),
            child: const Text('Saqlash', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _videoController?.value.isPlaying ?? false;
    final hasVideo = _videoController != null && _videoController!.value.isInitialized;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF11131A),
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFF00E5FF), size: 20),
            SizedBox(width: 6),
            Text('v3.5', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _showApiDialog,
            icon: Icon(Icons.key, color: _isApiSaved ? Colors.greenAccent : Colors.amber),
            tooltip: 'API Kalit',
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ElevatedButton(
              onPressed: _isBusy ? null : _runAIAutoMontaj,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFB300),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              child: const Text('⚡ AI AVTO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ElevatedButton(
              onPressed: _isBusy ? null : _exportVideo,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              child: const Text('EXPORT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 215,
            width: double.infinity,
            color: Colors.black,
            child: hasVideo
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      ColorFiltered(
                        colorFilter: _filters[_selectedFilter]!,
                        child: AspectRatio(
                          aspectRatio: _videoController!.value.aspectRatio,
                          child: VideoPlayer(_videoController!),
                        ),
                      ),
                      if (_overlayText.isNotEmpty)
                        Positioned(
                          bottom: 24,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(0, 0, 0, 0.65),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _overlayText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            isPlaying ? _videoController!.pause() : _videoController!.play();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: Color.fromRGBO(0, 0, 0, 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isPlaying ? Icons.pause : Icons.play_arrow,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: ElevatedButton.icon(
                      onPressed: _pickVideo,
                      icon: const Icon(Icons.add_circle_outline, size: 26),
                      label: const Text('Yangi Loyiha (+ Video tanlash)', style: TextStyle(fontSize: 15)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1A1E29),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
          ),

          if (hasVideo)
            Container(
              color: const Color(0xFF11131A),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Text(_formatMs(_currentPos), style: const TextStyle(fontSize: 11, color: Colors.white70)),
                  Expanded(
                    child: Slider(
                      value: _currentPos,
                      min: 0.0,
                      max: _videoDuration,
                      activeColor: const Color(0xFF00E5FF),
                      onChanged: (val) {
                        _videoController!.seekTo(Duration(milliseconds: val.toInt()));
                      },
                    ),
                  ),
                  Text(_formatMs(_videoDuration), style: const TextStyle(fontSize: 11, color: Colors.white70)),
                ],
              ),
            ),

          Container(
            color: const Color(0xFF141720),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _pickVideo,
                  child: const Icon(Icons.video_library, color: Color(0xFF00E5FF), size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _videoName ?? 'Video tanlanmagan',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ),
                ChoiceChip(
                  label: const Text('9:16', style: TextStyle(fontSize: 12)),
                  selected: _isShorts,
                  onSelected: (_) => setState(() => _isShorts = true),
                  selectedColor: const Color(0xFF00E5FF),
                  labelStyle: TextStyle(color: _isShorts ? Colors.black : Colors.white),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('16:9', style: TextStyle(fontSize: 12)),
                  selected: !_isShorts,
                  onSelected: (_) => setState(() => _isShorts = false),
                  selectedColor: const Color(0xFF00E5FF),
                  labelStyle: TextStyle(color: !_isShorts ? Colors.black : Colors.white),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_activeTab == 0) ...[
                    const Text('✂️ Kesish (Trim) va ⚡ Tezlik', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    if (hasVideo) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Oraliq: ${_formatMs(_trimRange.start)} — ${_formatMs(_trimRange.end)}',
                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                      RangeSlider(
                        values: _trimRange,
                        min: 0.0,
                        max: _videoDuration,
                        activeColor: const Color(0xFFFFB300),
                        onChanged: (values) {
                          setState(() => _trimRange = values);
                          _videoController!.seekTo(Duration(milliseconds: values.start.toInt()));
                        },
                      ),
                    ],
                    Text('Tezlik (Speed): ${_speed.toStringAsFixed(2)}x', style: const TextStyle(fontSize: 13)),
                    Slider(
                      value: _speed,
                      min: 0.25,
                      max: 3.0,
                      divisions: 11,
                      activeColor: const Color(0xFF00E5FF),
                      onChanged: _setSpeed,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('🔍 Pro Zoom + Sharpen (Eksportda)', style: TextStyle(fontSize: 13)),
                      value: _proSharpenZoom,
                      activeColor: const Color(0xFF00E5FF),
                      onChanged: (val) => setState(() => _proSharpenZoom = val),
                    ),
                  ] else if (_activeTab == 1) ...[
                    const Text('🎨 Jonli Rang Filtrlari', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _filters.keys.map((f) {
                        final selected = _selectedFilter == f;
                        return ChoiceChip(
                          label: Text(f),
                          selected: selected,
                          onSelected: (_) => setState(() => _selectedFilter = f),
                          selectedColor: const Color(0xFF00E5FF),
                          labelStyle: TextStyle(color: selected ? Colors.black : Colors.white),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text('✨ Effektlar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _effects.map((ef) {
                        final selected = _selectedEffects.contains(ef);
                        return FilterChip(
                          label: Text(ef),
                          selected: selected,
                          onSelected: (val) {
                            setState(() {
                              val ? _selectedEffects.add(ef) : _selectedEffects.remove(ef);
                            });
                          },
                          selectedColor: const Color(0xFFFFB300),
                          labelStyle: TextStyle(color: selected ? Colors.black : Colors.white),
                        );
                      }).toList(),
                    ),
                  ] else if (_activeTab == 2) ...[
                    const Text('🔤 Videoga Matn Qo\'shish', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _overlayTextController,
                      onChanged: (val) => setState(() => _overlayText = val),
                      decoration: InputDecoration(
                        hintText: 'Video ustida ko\'rinadigan matn...',
                        filled: true,
                        fillColor: const Color(0xFF151821),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ] else if (_activeTab == 3) ...[
                    const Text('🎬 Pro Shablonlar (AI uslubi)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _templates.map((t) {
                        final selected = _selectedTemplate == t;
                        return ChoiceChip(
                          label: Text(t),
                          selected: selected,
                          onSelected: (_) => setState(() => _selectedTemplate = t),
                          selectedColor: const Color(0xFFFFB300),
                          labelStyle: TextStyle(
                            color: selected ? Colors.black : Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (_isBusy)
                    const Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF)))
                  else
                    Text(_statusText, style: const TextStyle(color: Colors.amberAccent, fontSize: 13)),
                  if (_reportText.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151821),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color.fromRGBO(0, 229, 255, 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('🧠 AI Vision Tahlili', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00E5FF))),
                              IconButton(
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: _reportText));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Tahlil nusxalandi!')),
                                  );
                                },
                                icon: const Icon(Icons.copy, size: 18, color: Colors.white70),
                              ),
                            ],
                          ),
                          const Divider(color: Colors.white12),
                          Text(_reportText, style: const TextStyle(fontSize: 14, height: 1.5)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          BottomNavigationBar(
            type: BottomNavigationBarType.fixed,
            backgroundColor: const Color(0xFF11131A),
            selectedItemColor: const Color(0xFF00E5FF),
            unselectedItemColor: Colors.white54,
            currentIndex: _activeTab,
            onTap: (i) => setState(() => _activeTab = i),
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.content_cut), label: 'Kesish'),
              BottomNavigationBarItem(icon: Icon(Icons.auto_fix_high), label: 'Filtr/Effekt'),
              BottomNavigationBarItem(icon: Icon(Icons.text_fields), label: 'Matn'),
              BottomNavigationBarItem(icon: Icon(Icons.dashboard_customize), label: 'Shablon'),
            ],
          ),
        ],
      ),
    );
  }
}
