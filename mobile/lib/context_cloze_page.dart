import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _contextApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

class ContextClozePage extends StatefulWidget {
  const ContextClozePage({super.key});

  @override
  State<ContextClozePage> createState() => _ContextClozePageState();
}

class _ContextClozePageState extends State<ContextClozePage> {
  final FlutterTts tts = FlutterTts();
  String exam = 'CET4';
  List<Map<String, dynamic>> questions = [];
  int index = 0;
  int score = 0;
  int? selected;
  bool loading = false;
  bool speaking = false;
  String? error;
  int bestScore = 0;

  @override
  void initState() {
    super.initState();
    tts.setLanguage('en-GB');
    tts.setSpeechRate(0.42);
    tts.setCompletionHandler(() {
      if (mounted) setState(() => speaking = false);
    });
    _loadBest();
  }

  Future<void> _loadBest() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => bestScore = prefs.getInt('cloze_best_$exam') ?? 0);
  }

  Future<void> startPractice() async {
    setState(() {
      loading = true;
      error = null;
      questions = [];
      index = 0;
      score = 0;
      selected = null;
    });
    try {
      final response = await http.get(Uri.parse(
        '$_contextApiBaseUrl/api/v1/vocabulary?limit=200&shuffle=true&exam=$exam',
      ));
      if (response.statusCode != 200) {
        throw Exception('无法读取词库（HTTP ${response.statusCode}）');
      }
      final words = (jsonDecode(response.body) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
        ..shuffle(Random.secure());
      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString('vocabulary_context_cache');
      final cache = <String, Map<String, String>>{};
      if (rawCache != null) {
        try {
          final decoded = jsonDecode(rawCache) as Map<String, dynamic>;
          for (final entry in decoded.entries) {
            cache[entry.key] = Map<String, String>.from(entry.value as Map);
          }
        } catch (_) {
          // Start with an empty cache if the stored data is outdated.
        }
      }

      final built = <Map<String, dynamic>>[];
      for (final wordData in words) {
        if (built.length >= 5) break;
        final word = wordData['word'].toString();
        final meaning = wordData['meaning'].toString();
        final cacheKey = '$word|$meaning';
        var context = cache[cacheKey];
        if (context == null || (context['sentence'] ?? '').isEmpty) {
          final generated = await http.post(
            Uri.parse('$_contextApiBaseUrl/api/v1/ai/vocabulary-context'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'word': word,
              'meaning': meaning,
              'level': wordData['level']?.toString() ?? 'B1',
            }),
          );
          if (generated.statusCode != 200) {
            throw Exception('本地 AI 暂时无法生成语境，请确认 Ollama 已启动。');
          }
          final data = Map<String, dynamic>.from(jsonDecode(generated.body));
          context = {
            'sentence': data['sentence'].toString(),
            'translation': data['translation'].toString(),
          };
          cache[cacheKey] = context;
          await prefs.setString('vocabulary_context_cache', jsonEncode(cache));
        }
        final sentence = context['sentence']!;
        final blanked = sentence.replaceFirst(
          RegExp('\\b${RegExp.escape(word)}\\b', caseSensitive: false),
          '________',
        );
        if (blanked != sentence) {
          built.add({
            'word': word,
            'meaning': meaning,
            'sentence': sentence,
            'blanked': blanked,
            'translation': context['translation'] ?? '',
            'options': <String>[],
          });
        }
      }
      if (built.length < 4) {
        throw Exception('可用语境题不足，请稍后重试。');
      }
      for (final question in built) {
        final answer = question['word'].toString();
        final distractors = words
            .map((item) => item['word'].toString())
            .where((candidate) => candidate.toLowerCase() != answer.toLowerCase())
            .toSet()
            .toList()
          ..shuffle(Random.secure());
        question['options'] = <String>[answer, ...distractors.take(3)]
          ..shuffle(Random.secure());
      }
      if (!mounted) return;
      setState(() {
        questions = built;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> choose(int optionIndex) async {
    if (selected != null) return;
    final options = List<String>.from(questions[index]['options'] as List);
    setState(() {
      selected = optionIndex;
      if (options[optionIndex].toLowerCase() ==
          questions[index]['word'].toString().toLowerCase()) {
        score++;
      }
    });
  }

  Future<void> next() async {
    if (index < questions.length - 1) {
      setState(() {
        index++;
        selected = null;
      });
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (score > (prefs.getInt('cloze_best_$exam') ?? 0)) {
      await prefs.setInt('cloze_best_$exam', score);
    }
    if (!mounted) return;
    setState(() {
      bestScore = max(bestScore, score);
      index = questions.length;
    });
  }

  Future<void> speakSentence() async {
    await tts.stop();
    setState(() => speaking = true);
    await tts.speak(questions[index]['sentence'].toString());
  }

  @override
  void dispose() {
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finished = questions.isNotEmpty && index >= questions.length;
    return Scaffold(
      appBar: AppBar(title: const Text('语境填空挑战')),
      body: SafeArea(
        child: loading
            ? const Center(child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text('正在准备语境题，首次生成可能需要一点时间…'),
                ],
              ))
            : questions.isEmpty
                ? _setup()
                : finished
                    ? _result()
                    : _question(),
      ),
    );
  }

  Widget _setup() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('📖', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 12),
              const Text('把单词放进真实语境',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('读句子、听发音，根据上下文选出最合适的单词。每轮 5 题，语境由本地 AI 生成并缓存。', textAlign: TextAlign.center),
              const SizedBox(height: 22),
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
                  if (value != null) {
                    setState(() => exam = value);
                    _loadBest();
                  }
                },
              ),
              const SizedBox(height: 10),
              Text('历史最佳：$bestScore / 5',
                  style: const TextStyle(color: Colors.black54)),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startPractice,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('开始语境挑战'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _question() {
    final q = questions[index];
    final options = List<String>.from(q['options'] as List);
    final answered = selected != null;
    final correct = answered &&
        options[selected!].toLowerCase() == q['word'].toString().toLowerCase();
    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: (index + 1) / questions.length),
          const SizedBox(height: 16),
          Text('第 ${index + 1} / ${questions.length} 题    得分：$score',
              style: const TextStyle(color: Colors.black54)),
          const Spacer(),
          const Text('选择最适合填入空格的单词',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 18),
          Text(q['blanked'].toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, height: 1.6, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: speaking ? null : speakSentence,
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text('听完整句子'),
          ),
          const SizedBox(height: 16),
          ...List.generate(options.length, (i) {
            final isAnswer = options[i].toLowerCase() == q['word'].toString().toLowerCase();
            final isChosen = selected == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: OutlinedButton(
                onPressed: answered ? null : () => choose(i),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: answered && isAnswer
                      ? Colors.green.withValues(alpha: .12)
                      : answered && isChosen
                          ? Colors.red.withValues(alpha: .10)
                          : Colors.white,
                ),
                child: Text(options[i], style: const TextStyle(fontSize: 17)),
              ),
            );
          }),
          if (answered) ...[
            const SizedBox(height: 8),
            Text(correct ? '答对啦！✨' : '正确答案：${q['word']}',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800,
                    color: correct ? Colors.green : Colors.red)),
            Text('释义：${q['meaning']}', textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(q['translation'].toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54)),
          ],
          const Spacer(),
          FilledButton(
            onPressed: answered ? next : null,
            child: Text(index == questions.length - 1 ? '查看成绩' : '下一题'),
          ),
        ],
      ),
    );
  }

  Widget _result() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎉', style: TextStyle(fontSize: 68)),
              const Text('语境挑战完成！',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text('$score / ${questions.length}',
                  style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
              Text('历史最佳：$bestScore / 5'),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startPractice,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('再练一轮'),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => questions = []),
                child: const Text('更换考试词库'),
              ),
            ],
          ),
        ),
      );
}
