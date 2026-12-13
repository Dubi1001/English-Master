import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

void main() => runApp(const EnglishMasterApp());

class EnglishMasterApp extends StatelessWidget {
  const EnglishMasterApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'English Master',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFFFF8F2),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFF9B9B),
        surface: const Color(0xFFFFF8F2),
      ),
      fontFamily: 'Roboto',
    ),
    home: const VocabularyPage(),
  );
}

class VocabularyPage extends StatefulWidget {
  const VocabularyPage({super.key});
  @override
  State<VocabularyPage> createState() => _VocabularyPageState();
}

class _VocabularyPageState extends State<VocabularyPage> {
  final FlutterTts tts = FlutterTts();
  List<dynamic> words = [];
  int index = 0;
  bool loading = true;
  bool speaking = false;
  String? error;

  @override
  void initState() {
    super.initState();
    tts.setLanguage('en-US');
    tts.setSpeechRate(0.43);
    tts.setPitch(1.0);
    tts.setStartHandler(() => setState(() => speaking = true));
    tts.setCompletionHandler(() => setState(() => speaking = false));
    tts.setCancelHandler(() => setState(() => speaking = false));
    loadWords();
  }

  Future<void> loadWords() async {
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/api/v1/vocabulary?limit=200'),
      );
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      if (!mounted) return;
      setState(() {
        words = jsonDecode(response.body) as List<dynamic>;
        loading = false;
        error = words.isEmpty ? '词库暂时是空的，稍后再来看看吧。' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = '暂时连接不上学习服务，请检查网络或服务器。';
        loading = false;
      });
    }
  }

  Future<void> speak() async {
    if (words.isEmpty) return;
    await tts.stop();
    await tts.speak(words[index]['word'] as String);
  }

  Future<void> move(int delta) async {
    if (words.isEmpty) return;
    await tts.stop();
    setState(() => index = (index + delta).clamp(0, words.length - 1));
  }

  @override
  void dispose() {
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = words.isEmpty ? null : words[index] as Map<String, dynamic>;
    return Scaffold(
      body: SafeArea(
        child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
            ? _message()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 44, height: 44,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFE2D8), shape: BoxShape.circle),
                          child: const Icon(Icons.auto_awesome_rounded,
                            color: Color(0xFFEF8A78)),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('单词小星球', style: TextStyle(
                              fontSize: 21, fontWeight: FontWeight.w800,
                              color: Color(0xFF51413D))),
                            Text('每天一点点，英语进步多一点 ✨',
                              style: TextStyle(fontSize: 12,
                                color: Color(0xFFAA9189))),
                          ],
                        )),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20)),
                          child: Text('${index + 1} / ${words.length}',
                            style: const TextStyle(fontWeight: FontWeight.w700,
                              color: Color(0xFFB77B72))),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: (index + 1) / words.length,
                        minHeight: 8,
                        backgroundColor: const Color(0xFFF5E6DF),
                        color: const Color(0xFFFFA69B),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragEnd: (details) {
                        final velocity = details.primaryVelocity ?? 0;
                        if (velocity > 100) move(1); // swipe right = next
                        if (velocity < -100) move(-1);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFCA9E91).withValues(alpha: .13),
                                blurRadius: 24, offset: const Offset(0, 10)),
                            ],
                          ),
                          child: Stack(
                            children: [
                              Positioned(top: 18, right: 20,
                                child: Text('✿', style: TextStyle(
                                  fontSize: 42, color: Color(0xFFFFE5D9)))),
                              Positioned(bottom: 22, left: 20,
                                child: Text('♡', style: TextStyle(
                                  fontSize: 48, color: Color(0xFFFFE5D9)))),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 34),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF0E9),
                                        borderRadius: BorderRadius.circular(18)),
                                      child: Text(
                                        (current!['part_of_speech'] ?? 'word').toString(),
                                        style: const TextStyle(
                                          color: Color(0xFFD58A78),
                                          fontWeight: FontWeight.w700)),
                                    ),
                                    const SizedBox(height: 28),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(current['word'] as String,
                                        style: const TextStyle(
                                          fontSize: 48, fontWeight: FontWeight.w800,
                                          letterSpacing: -1.5,
                                          color: Color(0xFF51413D))),
                                    ),
                                    const SizedBox(height: 12),
                                    Text((current['phonetic'] ?? '').toString(),
                                      style: const TextStyle(fontSize: 18,
                                        color: Color(0xFFB49A91))),
                                    const SizedBox(height: 20),
                                    Material(
                                      color: const Color(0xFFFFE4DE),
                                      shape: const CircleBorder(),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: speak,
                                        child: Padding(
                                          padding: const EdgeInsets.all(19),
                                          child: Icon(
                                            speaking ? Icons.volume_up_rounded
                                              : Icons.play_arrow_rounded,
                                            size: 34,
                                            color: const Color(0xFFE9877D)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text('点我听发音',
                                      style: TextStyle(fontSize: 12,
                                        color: Color(0xFFB49A91))),
                                    const SizedBox(height: 30),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF8F4),
                                        borderRadius: BorderRadius.circular(20)),
                                      child: Column(
                                        children: [
                                          const Text('中文释义',
                                            style: TextStyle(fontSize: 12,
                                              color: Color(0xFFC49A8E))),
                                          const SizedBox(height: 7),
                                          Text(current['meaning'] as String,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(fontSize: 21,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF68524B))),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text('例句  ·  ${current['example'] ?? ''}',
                                        textAlign: TextAlign.left,
                                        style: const TextStyle(fontSize: 14,
                                          height: 1.6, color: Color(0xFF8D7770))),
                                    ),
                                    const Spacer(),
                                    const Text('👉 向右滑动，认识下一个单词',
                                      style: TextStyle(fontSize: 13,
                                        color: Color(0xFFCC9B8E))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                    child: Row(
                      children: [
                        Expanded(child: OutlinedButton.icon(
                          onPressed: index > 0 ? () => move(-1) : null,
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('上一个'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB77B72),
                            side: const BorderSide(color: Color(0xFFF1CFC5)),
                            padding: const EdgeInsets.symmetric(vertical: 15)),
                        )),
                        const SizedBox(width: 14),
                        Expanded(flex: 2, child: FilledButton.icon(
                          onPressed: index < words.length - 1
                            ? () => move(1) : null,
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('下一个单词'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFFA69B),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15)),
                        )),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _message() => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🐰', style: TextStyle(fontSize: 54)),
        const SizedBox(height: 16),
        Text(error ?? '出错啦', textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF806B64))),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () { setState(() { loading = true; error = null; }); loadWords(); },
          child: const Text('再试一次'),
        ),
      ]),
    ),
  );
}
