import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _spellingApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

class SpellingPracticePage extends StatefulWidget {
  const SpellingPracticePage({super.key});

  @override
  State<SpellingPracticePage> createState() => _SpellingPracticePageState();
}

class _SpellingPracticePageState extends State<SpellingPracticePage> {
  final FlutterTts tts = FlutterTts();
  final TextEditingController answerController = TextEditingController();
  String exam = 'CET4';
  List<Map<String, dynamic>> words = [];
  final Set<String> wrongIds = {};
  int index = 0;
  int score = 0;
  int bestScore = 0;
  bool loading = false;
  bool checked = false;
  bool revealed = false;
  String? error;

  @override
  void initState() {
    super.initState();
    tts.setLanguage('en-GB');
    tts.setSpeechRate(0.42);
    _loadBest();
  }

  Future<void> _loadBest() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => bestScore = prefs.getInt('spelling_best_$exam') ?? 0);
  }

  Future<void> startPractice() async {
    setState(() {
      loading = true;
      error = null;
      words = [];
      index = 0;
      score = 0;
      wrongIds.clear();
      checked = false;
      revealed = false;
      answerController.clear();
    });
    try {
      final response = await http.get(Uri.parse(
        '$_spellingApiBaseUrl/api/v1/vocabulary?limit=200&shuffle=true&exam=$exam&shuffle=true',
      ));
      if (response.statusCode != 200) {
        throw Exception('学习服务返回 ${response.statusCode}');
      }
      final fetched = (jsonDecode(response.body) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
        ..shuffle(Random.secure());
      if (fetched.isEmpty) throw Exception('这个词库暂时没有可练习的单词。');
      if (!mounted) return;
      setState(() {
        words = fetched.take(10).toList();
        loading = false;
      });
      await speakCurrent();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> speakCurrent() async {
    if (words.isEmpty) return;
    await tts.stop();
    await tts.speak(words[index]['word'].toString());
  }

  String _normalise(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');

  Future<void> checkAnswer() async {
    if (checked || words.isEmpty) return;
    final current = words[index];
    final correct = _normalise(answerController.text) ==
        _normalise(current['word'].toString());
    setState(() {
      checked = true;
      if (correct) {
        score++;
      } else {
        wrongIds.add((current['id'] ?? current['word']).toString());
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('spelling_wrong_$exam', wrongIds.toList());
  }

  Future<void> nextWord() async {
    if (index < words.length - 1) {
      setState(() {
        index++;
        checked = false;
        revealed = false;
        answerController.clear();
      });
      await speakCurrent();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getInt('spelling_best_$exam') ?? 0;
    if (score > previous) {
      await prefs.setInt('spelling_best_$exam', score);
    }
    if (!mounted) return;
    setState(() => bestScore = max(previous, score));
    setState(() => index = words.length);
  }

  @override
  void dispose() {
    answerController.dispose();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finished = words.isNotEmpty && index >= words.length;
    final current = words.isNotEmpty && !finished ? words[index] : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('拼写听写'),
        backgroundColor: const Color(0xFFFFF8F2),
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : words.isEmpty
                ? _setup()
                : finished
                    ? _result()
                    : _practice(current!),
      ),
    );
  }

  Widget _setup() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎧', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 12),
              const Text('听发音，拼单词',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('先听英文发音，再输入你听到的单词。每轮最多 10 题。',
                  textAlign: TextAlign.center),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                value: exam,
                decoration: const InputDecoration(labelText: '选择考试词库'),
                items: const [
                  DropdownMenuItem(value: 'CET4', child: Text('英语四级')),
                  DropdownMenuItem(value: 'CET6', child: Text('英语六级')),
                  DropdownMenuItem(value: 'IELTS', child: Text('雅思')),
                  DropdownMenuItem(value: 'TOEFL', child: Text('托福')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => exam = value);
                  _loadBest();
                },
              ),
              const SizedBox(height: 12),
              Text('历史最佳：$bestScore / 10'),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startPractice,
                  icon: const Icon(Icons.headphones_rounded),
                  label: const Text('开始听写'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _practice(Map<String, dynamic> current) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: (index + 1) / words.length),
            const SizedBox(height: 18),
            Text('第 ${index + 1} / ${words.length} 题    得分：$score',
                style: const TextStyle(color: Colors.black54)),
            const Spacer(),
            const Text('听一听，这个单词怎么拼？',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            Center(
              child: IconButton.filledTonal(
                onPressed: speakCurrent,
                iconSize: 42,
                tooltip: '重新播放发音',
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: answerController,
              enabled: !checked,
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
              enableSuggestions: false,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 2),
              decoration: InputDecoration(
                hintText: '输入英文单词',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onSubmitted: (_) => checkAnswer(),
            ),
            const SizedBox(height: 12),
            if (revealed)
              Text(
                current['meaning'].toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF9B756B)),
              ),
            if (checked)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  children: [
                    Text(
                      _normalise(answerController.text) ==
                              _normalise(current['word'].toString())
                          ? '拼写正确！太棒啦 ✨'
                          : '正确拼写：${current['word']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    Text(current['meaning'].toString(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54)),
                  ],
                ),
              ),
            const Spacer(),
            if (!checked)
              OutlinedButton.icon(
                onPressed: () => setState(() => revealed = !revealed),
                icon: const Icon(Icons.lightbulb_outline_rounded),
                label: Text(revealed ? '隐藏中文提示' : '显示中文提示'),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: checked ? nextWord : checkAnswer,
              child: Text(checked
                  ? (index == words.length - 1 ? '查看成绩' : '下一题')
                  : '检查答案'),
            ),
          ],
        ),
      );

  Widget _result() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🌟', style: TextStyle(fontSize: 72)),
              const Text('听写完成！',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text('$score / ${words.length}',
                  style: const TextStyle(
                      fontSize: 42, fontWeight: FontWeight.w800)),
              Text('历史最佳：$bestScore / 10'),
              Text('本轮错词：${wrongIds.length} 个，已保存本考试错词记录。'),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startPractice,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('再练一轮'),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  words = [];
                  index = 0;
                  error = null;
                }),
                child: const Text('更换考试词库'),
              ),
            ],
          ),
        ),
      );
}
