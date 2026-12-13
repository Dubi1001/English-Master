import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'quiz_page.dart';
import 'spelling_page.dart';
import 'learning_resources_page.dart';
import 'context_cloze_page.dart';
import 'learning_stats_page.dart';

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
  String selectedExam = 'ALL';
  final TextEditingController countController = TextEditingController(text: '10');
  bool loading = true;
  bool speaking = false;
  bool reviewMode = false;
  String? error;
  final Set<String> masteredIds = <String>{};
  final Set<String> wrongIds = <String>{};
  final Map<String, Map<String, dynamic>> reviewSchedule =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, String>> contextCache =
      <String, Map<String, String>>{};
  bool contextLoading = false;

  Set<String> get dueIds {
    final now = DateTime.now().toUtc();
    return reviewSchedule.entries
        .where((entry) {
          final due = DateTime.tryParse(entry.value['dueAt']?.toString() ?? '');
          return due != null && !due.isAfter(now);
        })
        .map((entry) => entry.key)
        .toSet();
  }

  @override
  void initState() {
    super.initState();
    tts.setLanguage('en-US');
    tts.setSpeechRate(0.43);
    tts.setPitch(1.0);
    tts.setStartHandler(() => setState(() => speaking = true));
    tts.setCompletionHandler(() => setState(() => speaking = false));
    tts.setCancelHandler(() => setState(() => speaking = false));
    _loadProgress();
    _loadContextCache();
    loadWords();
  }

  Future<void> _loadContextCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('vocabulary_context_cache');
    if (raw == null || !mounted) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        contextCache
          ..clear()
          ..addAll(decoded.map((key, value) => MapEntry(
            key, Map<String, String>.from(value as Map))));
      });
    } catch (_) {
      // Ignore an outdated or malformed local cache.
    }
  }

  Future<void> _generateContext() async {
    if (words.isEmpty || contextLoading) return;
    final current = words[index] as Map<String, dynamic>;
    final word = current['word'].toString();
    final cacheKey = '$word|${current['meaning']}';
    setState(() => contextLoading = true);
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/v1/ai/vocabulary-context'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'word': word,
          'meaning': current['meaning'].toString(),
          'level': current['level']?.toString() ?? 'B1',
        }),
      );
      if (response.statusCode != 200) {
        throw Exception('本地 AI 暂不可用（HTTP ${response.statusCode}）');
      }
      final data = Map<String, dynamic>.from(jsonDecode(response.body));
      final context = <String, String>{
        'sentence': data['sentence'].toString(),
        'translation': data['translation'].toString(),
      };
      contextCache[cacheKey] = context;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('vocabulary_context_cache', jsonEncode(contextCache));
      if (!mounted) return;
      setState(() => contextLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => contextLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('生成语境失败：${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<void> _speakContext(String sentence) async {
    await tts.stop();
    await tts.speak(sentence);
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final suffix = selectedExam.toLowerCase();
    setState(() {
      masteredIds
        ..clear()
        ..addAll(prefs.getStringList('mastered_words_$suffix') ??
            (selectedExam == 'ALL' ? prefs.getStringList('mastered_words') : null) ??
            <String>[]);
      wrongIds
        ..clear()
        ..addAll(prefs.getStringList('wrong_words_$suffix') ??
            (selectedExam == 'ALL' ? prefs.getStringList('wrong_words') : null) ??
            <String>[]);
      reviewSchedule
        ..clear()
        ..addAll(() {
          final raw = prefs.getString('review_schedule_$suffix');
          if (raw == null) return <String, Map<String, dynamic>>{};
          try {
            final decoded = jsonDecode(raw) as Map<String, dynamic>;
            return decoded.map((key, value) => MapEntry(
              key, Map<String, dynamic>.from(value as Map)));
          } catch (_) {
            return <String, Map<String, dynamic>>{};
          }
        }());
    });
  }

  Future<void> _markCurrent(bool mastered) async {
    if (words.isEmpty) return;
    final id = (words[index]['id'] ?? words[index]['word']).toString();
    final now = DateTime.now().toUtc();
    final previous = reviewSchedule[id] ?? <String, dynamic>{};
    if (mastered) {
      final repetitions = ((previous['repetitions'] as num?)?.toInt() ?? 0) + 1;
      final previousInterval = (previous['intervalDays'] as num?)?.toInt() ?? 0;
      const intervals = <int>[1, 3, 7, 14, 30, 60];
      final intervalDays = repetitions <= intervals.length
          ? intervals[repetitions - 1]
          : (previousInterval * 2).clamp(1, 180).toInt();
      reviewSchedule[id] = {
        'repetitions': repetitions,
        'intervalDays': intervalDays,
        'dueAt': now.add(Duration(days: intervalDays)).toIso8601String(),
      };
    } else {
      reviewSchedule[id] = {
        'repetitions': 0,
        'intervalDays': 0,
        'dueAt': now.toIso8601String(),
      };
    }
    setState(() {
      if (mastered) { masteredIds.add(id); wrongIds.remove(id); }
      else { wrongIds.add(id); masteredIds.remove(id); }
    });
    final prefs = await SharedPreferences.getInstance();
    final suffix = selectedExam.toLowerCase();
    await prefs.setStringList('mastered_words_$suffix', masteredIds.toList());
    await prefs.setStringList('wrong_words_$suffix', wrongIds.toList());
    await prefs.setString('review_schedule_$suffix', jsonEncode(reviewSchedule));
    if (index < words.length - 1) await move(1);
  }

  Future<List<dynamic>> _loadOfflineWords() async {
    final raw = await rootBundle.loadString('assets/vocabulary.json');
    return (jsonDecode(raw) as List<dynamic>).toList();
  }

  Future<void> loadWords() async {
    setState(() {
      loading = true;
      error = null;
    });
    List<dynamic> fetched = [];
    var loadedFromOffline = false;
    try {
      // The bundled dataset makes the core vocabulary experience work without a server.
      fetched = await _loadOfflineWords();
      loadedFromOffline = true;
    } catch (_) {
      // Continue to the configured API if the bundled asset is unavailable.
    }

    if (fetched.isEmpty) {
      try {
        final response = await http.get(
          Uri.parse('$apiBaseUrl/api/v1/vocabulary?limit=200&shuffle=true${selectedExam == 'ALL' ? '' : '&exam=$selectedExam'}'),
        ).timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          fetched = (jsonDecode(response.body) as List<dynamic>).toList();
        }
      } catch (_) {
        // The offline dataset is the normal path; API access is optional.
      }
    }

    if (!mounted) return;
    setState(() {
      if (selectedExam != 'ALL') {
        fetched = fetched.where((w) =>
          ((w['exam_tags'] as List<dynamic>?) ?? const [])
            .map((tag) => tag.toString()).contains(selectedExam)).toList();
      }
      if (reviewMode) {
        final reviewIds = <String>{...wrongIds, ...dueIds};
        fetched = fetched.where((w) =>
          reviewIds.contains((w['id'] ?? w['word']).toString())).toList();
      }
      fetched.shuffle(Random.secure());
      final requestedCount = int.tryParse(countController.text.trim()) ?? 10;
      words = fetched.take(requestedCount.clamp(1, 200).toInt()).toList();
      index = 0;
      loading = false;
      error = words.isEmpty
          ? (reviewMode ? '这个考试词库暂时没有待复习错词。' : '当前筛选下暂时没有词汇。')
          : null;
      if (words.isNotEmpty && loadedFromOffline) {
        // No server required for vocabulary browsing, pronunciation or local practice.
      }
    });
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
    countController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = words.isEmpty ? null : words[index] as Map<String, dynamic>;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF8F2),
        elevation: 0,
        actions: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton.filledTonal(
            tooltip: '词义闯关',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const VocabularyQuizPage())),
            icon: const Icon(Icons.quiz_rounded),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton.filledTonal(
            tooltip: '拼写听写',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SpellingPracticePage())),
            icon: const Icon(Icons.edit_note_rounded),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton.filledTonal(
            tooltip: '语境填空',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ContextClozePage())),
            icon: const Icon(Icons.menu_book_rounded),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton.filledTonal(
            tooltip: '学习数据',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LearningStatsPage())),
            icon: const Icon(Icons.insights_rounded),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: IconButton.filledTonal(
            tooltip: 'B站四六级资源',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LearningResourcesPage())),
            icon: const Icon(Icons.ondemand_video_rounded),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AiChatPage())),
            icon: const Icon(Icons.chat_bubble_rounded),
            label: const Text('AI 陪练'),
          ),
        ),
      ],
      ),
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
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('选择你的学习计划', style: TextStyle(
                            fontWeight: FontWeight.w800, color: Color(0xFF68524B))),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<String>(
                                  value: selectedExam,
                                  decoration: InputDecoration(
                                    labelText: '词库',
                                    isDense: true,
                                    filled: true,
                                    fillColor: const Color(0xFFFFF8F4),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none),
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: 'ALL', child: Text('全部词汇')),
                                    DropdownMenuItem(value: 'CET4', child: Text('英语四级')),
                                    DropdownMenuItem(value: 'CET6', child: Text('英语六级')),
                                    DropdownMenuItem(value: 'IELTS', child: Text('雅思')),
                                    DropdownMenuItem(value: 'TOEFL', child: Text('托福')),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() => selectedExam = value);
                                      _loadProgress();
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: countController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: '学习词数',
                                    hintText: '1–200',
                                    isDense: true,
                                    filled: true,
                                    fillColor: const Color(0xFFFFF8F4),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () {
                                final count = int.tryParse(countController.text.trim());
                                if (count == null || count < 1 || count > 200) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('请输入 1 到 200 之间的整数词数')));
                                  return;
                                }
                                setState(() { loading = true; error = null; reviewMode = false; });
                                loadWords();
                              },
                              icon: const Icon(Icons.shuffle_rounded),
                              label: const Text('开始学习 · 随机乱序'),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFFA69B),
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: Text(
                                '已掌握 ${masteredIds.length} 词 · 错词 ${wrongIds.length} 词 · 今日到期 ${dueIds.length} 词',
                                style: const TextStyle(fontSize: 12, color: Color(0xFFAA9189)),
                              )),
                              TextButton.icon(
                                onPressed: wrongIds.isEmpty && dueIds.isEmpty ? null : () {
                                  setState(() {
                                    loading = true;
                                    error = null;
                                    reviewMode = true;
                                  });
                                  loadWords();
                                },
                                icon: const Icon(Icons.replay_rounded, size: 16),
                                label: const Text('复习错词 / 到期词'),
                              ),
                            ],
                          ),
                        ],
                      ),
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
                                child: SingleChildScrollView(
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
                                        (current!['category'] ?? current['part_of_speech'] ?? 'word').toString(),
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
                                    if ((current['example'] ?? '').toString().isNotEmpty)
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text('例句  ·  ${current['example']}',
                                          textAlign: TextAlign.left,
                                          style: const TextStyle(fontSize: 13,
                                            height: 1.45, color: Color(0xFF8D7770))),
                                      ),
                                    const SizedBox(height: 8),
                                    if (contextCache['${current['word']}|${current['meaning']}'] != null) ...[
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEFF8F0),
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Expanded(child: Text('🌱 AI 语境背诵',
                                                  style: TextStyle(fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xFF64856A)))),
                                                IconButton(
                                                  visualDensity: VisualDensity.compact,
                                                  tooltip: '朗读语境例句',
                                                  onPressed: () => _speakContext(
                                                    contextCache['${current['word']}|${current['meaning']}']!['sentence']!),
                                                  icon: const Icon(Icons.volume_up_rounded, size: 20),
                                                ),
                                              ],
                                            ),
                                            Text(contextCache['${current['word']}|${current['meaning']}']!['sentence']!,
                                              style: const TextStyle(fontSize: 14,
                                                height: 1.45, color: Color(0xFF506B55))),
                                            const SizedBox(height: 4),
                                            Text(contextCache['${current['word']}|${current['meaning']}']!['translation']!,
                                              style: const TextStyle(fontSize: 12,
                                                color: Color(0xFF829783))),
                                          ],
                                        ),
                                      ),
                                    ] else
                                      SizedBox(
                                        width: double.infinity,
                                        child: OutlinedButton.icon(
                                          onPressed: contextLoading ? null : _generateContext,
                                          icon: contextLoading
                                              ? const SizedBox(width: 16, height: 16,
                                                  child: CircularProgressIndicator(strokeWidth: 2))
                                              : const Icon(Icons.auto_awesome_rounded, size: 18),
                                          label: Text(contextLoading ? '正在生成语境…' : 'AI 生成语境背诵'),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    const Text('👉 向右滑动，认识下一个单词',
                                      style: TextStyle(fontSize: 12,
                                        color: Color(0xFFCC9B8E)),
                                    ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Row(children: [
                      Expanded(child: OutlinedButton.icon(
                        onPressed: () => _markCurrent(false),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('还不认识 · 加入复习'),
                      )),
                      const SizedBox(width: 12),
                      Expanded(child: FilledButton.icon(
                        onPressed: () => _markCurrent(true),
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('认识了'),
                      )),
                    ]),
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
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🐰', style: TextStyle(fontSize: 54)),
        const SizedBox(height: 16),
        Text(error ?? '出错啦', textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF806B64))),
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('先设置你的学习计划', style: const TextStyle(
            fontWeight: FontWeight.w800, color: Color(0xFF68524B))),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: selectedExam,
          decoration: const InputDecoration(labelText: '考试词库'),
          items: const [
            DropdownMenuItem(value: 'ALL', child: Text('全部词汇')),
            DropdownMenuItem(value: 'CET4', child: Text('英语四级')),
            DropdownMenuItem(value: 'CET6', child: Text('英语六级')),
            DropdownMenuItem(value: 'IELTS', child: Text('雅思')),
            DropdownMenuItem(value: 'TOEFL', child: Text('托福')),
          ],
          onChanged: (v) {
            if (v != null) {
              setState(() => selectedExam = v);
              _loadProgress();
            }
          },
        ),
        const SizedBox(height: 8),
        TextField(
          controller: countController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: '学习词数（1–200）'),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () {
              final count = int.tryParse(countController.text.trim());
              if (count == null || count < 1 || count > 200) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('请输入 1 到 200 之间的整数词数')));
                return;
              }
              setState(() { loading = true; error = null; reviewMode = false; });
              loadWords();
            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('重新连接并开始学习'),
          ),
        ),
      ]),
    ),
  );
}


class AiChatPage extends StatefulWidget {
  const AiChatPage({super.key});
  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  final TextEditingController input = TextEditingController();
  final ScrollController scroll = ScrollController();
  final FlutterTts voice = FlutterTts();
  final stt.SpeechToText speech = stt.SpeechToText();
  final List<Map<String, String>> messages = [];
  bool sending = false;
  bool speaking = false;
  bool listening = false;
  bool speechAvailable = false;
  bool autoSpeak = true;
  String level = 'B1';

  @override
  void initState() {
    super.initState();
    // Uses the device's available en-GB voice; voice quality varies by device.
    voice.setLanguage('en-GB');
    voice.setSpeechRate(0.44);
    voice.setPitch(1.0);
    voice.setCompletionHandler(() { if (mounted) setState(() => speaking = false); });
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    speechAvailable = await speech.initialize(
      onStatus: (status) {
        if (mounted) setState(() => listening = status == 'listening');
      },
      onError: (_) {
        if (mounted) setState(() => listening = false);
      },
    );
    if (mounted) setState(() {});
  }

  Future<void> toggleListening() async {
    if (!speechAvailable) {
      await _initSpeech();
      if (!speechAvailable) return;
    }
    if (speech.isListening) {
      await speech.stop();
      return;
    }
    await voice.stop();
    await speech.listen(
      localeId: 'en_GB',
      listenFor: const Duration(seconds: 45),
      pauseFor: const Duration(seconds: 4),
      partialResults: true,
      onResult: (result) {
        input.value = TextEditingValue(
          text: result.recognizedWords,
          selection: TextSelection.collapsed(offset: result.recognizedWords.length),
        );
        if (mounted) setState(() {});
      },
    );
    if (mounted) setState(() => listening = true);
  }

  Future<void> send() async {
    if (speech.isListening) await speech.stop();
    final text = input.text.trim();
    if (text.isEmpty || sending) return;
    setState(() {
      messages.add({'role': 'user', 'content': text});
      input.clear();
      sending = true;
    });
    _scrollDown();
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/v1/ai/chat'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'level': level,
          'messages': messages.map((m) => {
            'role': m['role'], 'content': m['content']
          }).toList(),
        }),
      );
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        messages.add({'role': 'assistant', 'content': data['answer']?.toString() ?? '抱歉，我没有生成回答。'});
        sending = false;
      });
      _scrollDown();
      if (autoSpeak && data['answer'] != null) {
        await readAloud(data['answer'].toString());
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        messages.add({'role': 'assistant', 'content': '暂时连接不上 AI。请确认服务器已启动，并且 Ollama 正在运行。'});
        sending = false;
      });
      _scrollDown();
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> readAloud(String text) async {
    await voice.stop();
    setState(() => speaking = true);
    await voice.speak(text);
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    voice.stop();
    speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('AI 英语伙伴', style: TextStyle(fontWeight: FontWeight.w800)),
        Text('British English · 温柔陪你练口语', style: TextStyle(fontSize: 11)),
      ]),
      backgroundColor: const Color(0xFFFFF8F2),
      actions: [
        PopupMenuButton<String>(
          initialValue: level,
          tooltip: '英语水平',
          onSelected: (v) => setState(() => level = v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'A1', child: Text('初级 A1')),
            PopupMenuItem(value: 'A2', child: Text('基础 A2')),
            PopupMenuItem(value: 'B1', child: Text('中级 B1')),
            PopupMenuItem(value: 'B2', child: Text('中高级 B2')),
            PopupMenuItem(value: 'C1', child: Text('高级 C1')),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(child: Text(level, style: const TextStyle(fontWeight: FontWeight.bold))),
          ),
        ),
      ],
    ),
    body: Column(children: [
      Container(
        margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEAE2), borderRadius: BorderRadius.circular(18)),
        child: const Row(children: [
          Text('🪄', style: TextStyle(fontSize: 26)),
          SizedBox(width: 10),
          Expanded(child: Text(
            '和 AI 用英语聊天吧！它会温柔纠正语法，并用清晰的英式英语朗读回答。',
            style: TextStyle(color: Color(0xFF805D53), height: 1.4))),
        ]),
      ),
      Expanded(
        child: messages.isEmpty
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('☕', style: TextStyle(fontSize: 48)),
              SizedBox(height: 12),
              Text('Hello! Shall we practise English?',
                style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF715B53))),
              SizedBox(height: 6),
              Text('试着用英文介绍一下自己吧～',
                style: TextStyle(color: Color(0xFFB49A91))),
            ]))
          : ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              itemCount: messages.length + (sending ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == messages.length) {
                  return const Padding(padding: EdgeInsets.all(12),
                    child: Align(alignment: Alignment.centerLeft,
                      child: Text('AI 正在思考… 💭', style: TextStyle(color: Color(0xFFB49A91)))));
                }
                final m = messages[i];
                final mine = m['role'] == 'user';
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .82),
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: mine ? const Color(0xFFFFDCD4) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: const Color(0xFFCA9E91).withValues(alpha: .08), blurRadius: 8)],
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m['content']!, style: const TextStyle(
                        color: Color(0xFF594943), height: 1.5, fontSize: 15)),
                      if (!mine) Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: '用英式英语朗读',
                          onPressed: () => readAloud(m['content']!),
                          icon: Icon(Icons.volume_up_rounded,
                            color: speaking ? const Color(0xFFE9877D) : const Color(0xFFB98A7D)),
                        ),
                      ),
                    ]),
                  ),
                );
              },
            ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Row(children: [
          Icon(listening ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
            color: listening ? const Color(0xFFE9877D) : const Color(0xFFB49A91), size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text(
            listening ? '正在聆听英式英语…说完后点麦克风停止' : '语音识别：English (UK)',
            style: const TextStyle(fontSize: 11, color: Color(0xFFB49A91)))),
          const Text('自动朗读', style: TextStyle(fontSize: 11, color: Color(0xFF9B8178))),
          Switch.adaptive(value: autoSpeak, onChanged: (v) => setState(() => autoSpeak = v)),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: listening ? const Color(0xFFE9877D) : const Color(0xFFFFE4DE),
              child: IconButton(
                tooltip: listening ? '停止录音' : '开始语音输入',
                onPressed: sending ? null : toggleListening,
                icon: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: listening ? Colors.white : const Color(0xFFE9877D)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: TextField(
              controller: input,
              minLines: 1, maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => send(),
              decoration: InputDecoration(
                hintText: '输入英文或中文，开始聊天…',
                filled: true, fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              ),
            )),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 25, backgroundColor: const Color(0xFFFFA69B),
              child: IconButton(
                onPressed: sending ? null : send,
                icon: const Icon(Icons.send_rounded, color: Colors.white),
              ),
            ),
          ]),
        ),
      ),
    ]),
  );
}
