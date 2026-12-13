import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _quizApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

class VocabularyQuizPage extends StatefulWidget {
  const VocabularyQuizPage({super.key});

  @override
  State<VocabularyQuizPage> createState() => _VocabularyQuizPageState();
}

class _VocabularyQuizPageState extends State<VocabularyQuizPage> {
  String exam = 'CET4';
  List<Map<String, dynamic>> questions = [];
  int questionIndex = 0;
  int score = 0;
  int? selectedOption;
  bool loading = false;
  String? error;
  int bestScore = 0;

  Future<void> _loadBestScore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => bestScore = prefs.getInt('quiz_best_$exam') ?? 0);
  }

  Future<void> startQuiz() async {
    setState(() {
      loading = true;
      error = null;
      questions = [];
      questionIndex = 0;
      score = 0;
      selectedOption = null;
    });
    try {
      final response = await http.get(Uri.parse(
        '$_quizApiBaseUrl/api/v1/vocabulary?limit=200&exam=$exam&shuffle=true',
      ));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final words = (jsonDecode(response.body) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
        ..shuffle(Random.secure());
      if (words.length < 4) {
        throw Exception('词库至少需要 4 个词才能开始选择题。');
      }
      final count = min(10, words.length);
      final built = <Map<String, dynamic>>[];
      for (var i = 0; i < count; i++) {
        final answer = words[i];
        final distractors = words.where((w) => w['id'] != answer['id']).toList()
          ..shuffle(Random.secure());
        final options = <String>[
          answer['meaning'].toString(),
          ...distractors.take(3).map((w) => w['meaning'].toString()),
        ]..shuffle(Random.secure());
        built.add({
          'word': answer['word'],
          'phonetic': answer['phonetic'] ?? '',
          'answer': answer['meaning'].toString(),
          'options': options,
        });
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
    if (selectedOption != null) return;
    final current = questions[questionIndex];
    final correct = current['options'][optionIndex] == current['answer'];
    setState(() {
      selectedOption = optionIndex;
      if (correct) score++;
    });
  }

  Future<void> nextQuestion() async {
    if (questionIndex < questions.length - 1) {
      setState(() {
        questionIndex++;
        selectedOption = null;
      });
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getInt('quiz_best_$exam') ?? 0;
    if (score > previous) {
      await prefs.setInt('quiz_best_$exam', score);
    }
    if (!mounted) return;
    setState(() {
      bestScore = max(bestScore, score);
      questionIndex = questions.length;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadBestScore();
  }

  @override
  Widget build(BuildContext context) {
    final finished = questions.isNotEmpty && questionIndex >= questions.length;
    final current = questions.isNotEmpty && !finished
        ? questions[questionIndex]
        : null;
    return Scaffold(
      appBar: AppBar(title: const Text('词义闯关')),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : questions.isEmpty
                ? _setup()
                : finished
                    ? _result()
                    : _question(current!),
      ),
    );
  }

  Widget _setup() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🧠', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 12),
              const Text('词义闯关', style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('根据英文单词，选出正确的中文释义',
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
                  if (value != null) {
                    setState(() => exam = value);
                    _loadBestScore();
                  }
                },
              ),
              const SizedBox(height: 12),
              Text('历史最佳：$bestScore / 10',
                style: const TextStyle(color: Colors.black54)),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startQuiz,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('开始 10 题挑战'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _question(Map<String, dynamic> current) {
    final options = List<String>.from(current['options'] as List);
    final answered = selectedOption != null;
    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: (questionIndex + 1) / questions.length),
          const SizedBox(height: 18),
          Text('第 ${questionIndex + 1} / ${questions.length} 题    得分：$score',
            style: const TextStyle(color: Colors.black54)),
          const Spacer(),
          Text(current['word'].toString(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(current['phonetic'].toString(),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, fontSize: 17)),
          const SizedBox(height: 30),
          ...List.generate(options.length, (i) {
            final isAnswer = options[i] == current['answer'];
            final isSelected = selectedOption == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                onPressed: answered ? null : () => choose(i),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                  backgroundColor: answered && isAnswer
                      ? Colors.green.withValues(alpha: .12)
                      : answered && isSelected
                          ? Colors.red.withValues(alpha: .10)
                          : Colors.white,
                  side: BorderSide(
                    color: answered && isAnswer
                        ? Colors.green
                        : answered && isSelected
                            ? Colors.red
                            : Colors.black12),
                ),
                child: Text(options[i], textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16)),
              ),
            );
          }),
          if (answered)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                options[selectedOption!] == current['answer']
                    ? '答对啦！继续保持 ✨'
                    : '正确答案：${current['answer']}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: options[selectedOption!] == current['answer']
                      ? Colors.green
                      : Colors.red),
              ),
            ),
          const Spacer(),
          FilledButton(
            onPressed: answered ? nextQuestion : null,
            child: Text(questionIndex == questions.length - 1 ? '查看成绩' : '下一题'),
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
              const Text('🏆', style: TextStyle(fontSize: 72)),
              const Text('挑战完成！',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text('$score / ${questions.length}',
                style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
              Text('历史最佳：$bestScore / 10'),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: startQuiz,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('再挑战一次'),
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
