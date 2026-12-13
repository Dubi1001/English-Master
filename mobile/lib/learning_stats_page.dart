import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LearningStatsPage extends StatefulWidget {
  const LearningStatsPage({super.key});

  @override
  State<LearningStatsPage> createState() => _LearningStatsPageState();
}

class _LearningStatsPageState extends State<LearningStatsPage> {
  static const exams = <String, String>{
    'CET4': '英语四级',
    'CET6': '英语六级',
    'IELTS': '雅思',
    'TOEFL': '托福',
  };

  Map<String, Map<String, int>> stats = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc();
    final result = <String, Map<String, int>>{};
    for (final exam in exams.keys) {
      final suffix = exam.toLowerCase();
      final mastered = prefs.getStringList('mastered_words_$suffix') ?? [];
      final wrong = prefs.getStringList('wrong_words_$suffix') ?? [];
      var due = 0;
      final rawSchedule = prefs.getString('review_schedule_$suffix');
      if (rawSchedule != null) {
        try {
          final schedule = jsonDecode(rawSchedule) as Map<String, dynamic>;
          for (final value in schedule.values) {
            if (value is Map) {
              final dueAt = DateTime.tryParse(value['dueAt']?.toString() ?? '');
              if (dueAt != null && !dueAt.isAfter(now)) due++;
            }
          }
        } catch (_) {
          // Ignore damaged local progress instead of blocking the dashboard.
        }
      }
      result[exam] = {
        'mastered': mastered.length,
        'wrong': wrong.length,
        'due': due,
        'quiz': prefs.getInt('quiz_best_$exam') ?? 0,
        'spelling': prefs.getInt('spelling_best_$exam') ?? 0,
        'cloze': prefs.getInt('cloze_best_$exam') ?? 0,
      };
    }
    if (!mounted) return;
    setState(() {
      stats = result;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final totalMastered = stats.values.fold<int>(0, (sum, row) => sum + (row['mastered'] ?? 0));
    final totalDue = stats.values.fold<int>(0, (sum, row) => sum + (row['due'] ?? 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('学习数据'),
        backgroundColor: const Color(0xFFFFF8F2),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(child: _summaryCard('累计掌握', '$totalMastered', Icons.check_circle_rounded)),
                      const SizedBox(width: 12),
                      Expanded(child: _summaryCard('今日待复习', '$totalDue', Icons.event_repeat_rounded)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text('各考试词库', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  for (final entry in exams.entries)
                    _examCard(entry.value, stats[entry.key] ?? {}),
                  const SizedBox(height: 12),
                  const Text(
                    '说明：数据保存在当前设备中。掌握数、错词数和到期复习数来自单词学习记录；闯关、听写和语境成绩为各模块历史最佳题数。卸载应用或清除应用数据可能导致本地记录丢失。',
                    style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.5),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFFE88787)),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
              Text(title, style: const TextStyle(color: Colors.black54)),
            ],
          ),
        ),
      );

  Widget _examCard(String title, Map<String, int> row) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _metric('已掌握', row['mastered'] ?? 0, Icons.check_rounded),
                  _metric('错词', row['wrong'] ?? 0, Icons.close_rounded),
                  _metric('待复习', row['due'] ?? 0, Icons.schedule_rounded),
                ],
              ),
              const Divider(height: 22),
              const Text('历史最佳', style: TextStyle(fontSize: 12, color: Colors.black54)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _score('词义闯关', row['quiz'] ?? 0),
                  _score('拼写听写', row['spelling'] ?? 0),
                  _score('语境填空', row['cloze'] ?? 0),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _metric(String label, int value, IconData icon) => Chip(
        avatar: Icon(icon, size: 16),
        label: Text('$label $value'),
        visualDensity: VisualDensity.compact,
      );

  Widget _score(String label, int value) => Column(
        children: [
          Text('$value', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      );
}
