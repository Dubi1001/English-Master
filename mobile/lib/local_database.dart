import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Device-local database shared by the Android and Windows builds.
/// Learning records never require a network connection or an account.
class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    if (Platform.isWindows) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final root = await getApplicationSupportDirectory();
    await Directory(root.path).create(recursive: true);
    final path = p.join(root.path, 'english_master.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE vocabulary (
          id TEXT PRIMARY KEY, word TEXT NOT NULL, phonetic TEXT,
          part_of_speech TEXT, meaning TEXT NOT NULL, example TEXT,
          exam_tags TEXT NOT NULL, level TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE courses (
          id TEXT PRIMARY KEY, title TEXT NOT NULL, level TEXT,
          exam_tags TEXT NOT NULL, description TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE lessons (
          id TEXT PRIMARY KEY, course_id TEXT, title TEXT NOT NULL,
          skill TEXT, level TEXT, exam_tags TEXT NOT NULL,
          content TEXT NOT NULL, questions TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE vocabulary_reviews (
          vocabulary_id TEXT PRIMARY KEY, repetitions INTEGER NOT NULL DEFAULT 0,
          interval_days INTEGER NOT NULL DEFAULT 0, ease REAL NOT NULL DEFAULT 2.5,
          due_at TEXT, last_remembered INTEGER NOT NULL DEFAULT 0,
          review_count INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute('''
        CREATE TABLE practice_attempts (
          id INTEGER PRIMARY KEY AUTOINCREMENT, vocabulary_id TEXT NOT NULL,
          mode TEXT NOT NULL, answer TEXT NOT NULL, correct INTEGER NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE lesson_completions (
          lesson_id TEXT PRIMARY KEY, completed_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE app_settings (
          key TEXT PRIMARY KEY, value TEXT NOT NULL
        )
      ''');
    });
    await _seedBundledContent(_db!);
    return _db!;
  }

  Future<void> _seedBundledContent(Database db) async {
    const contentVersion = '2';
    final seeded = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: ['bundled_content_version'],
      limit: 1,
    );
    if (seeded.isNotEmpty && seeded.first['value'] == contentVersion) return;
    // Seed with INSERT OR IGNORE on every launch so app updates add new
    // vocabulary without overwriting the learner's existing review history.
    final vocabulary = jsonDecode(
      await rootBundle.loadString('assets/data/vocabulary.json'),
    ) as List<dynamic>;
    final courses = jsonDecode(
      await rootBundle.loadString('assets/data/courses.json'),
    ) as List<dynamic>;
    final lessons = jsonDecode(
      await rootBundle.loadString('assets/data/lessons.json'),
    ) as List<dynamic>;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final item in vocabulary) {
        final v = Map<String, dynamic>.from(item as Map);
        batch.insert('vocabulary', {
          'id': v['id'], 'word': v['word'], 'phonetic': v['phonetic'],
          'part_of_speech': v['part_of_speech'], 'meaning': v['meaning'],
          'example': v['example'], 'exam_tags': jsonEncode(v['exam_tags'] ?? []),
          'level': v['level'],
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final item in courses) {
        final c = Map<String, dynamic>.from(item as Map);
        batch.insert('courses', {
          'id': c['id'], 'title': c['title'], 'level': c['level'],
          'exam_tags': jsonEncode(c['exam_tags'] ?? []),
          'description': c['description'],
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final item in lessons) {
        final l = Map<String, dynamic>.from(item as Map);
        batch.insert('lessons', {
          'id': l['id'], 'course_id': l['course_id'], 'title': l['title'],
          'skill': l['skill'], 'level': l['level'],
          'exam_tags': jsonEncode(l['exam_tags'] ?? []),
          'content': jsonEncode(l['content'] ?? {}),
          'questions': jsonEncode(l['questions'] ?? []),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);
    });
    await db.insert(
      'app_settings',
      {'key': 'bundled_content_version', 'value': contentVersion},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, Object?>>> vocabulary({String exam = 'ALL'}) async {
    final db = await database;
    final rows = await db.query('vocabulary', orderBy: 'word COLLATE NOCASE');
    if (exam == 'ALL') return rows;
    return rows.where((row) {
      final tags = jsonDecode(row['exam_tags'] as String) as List;
      return tags.contains(exam);
    }).toList();
  }

  Future<List<Map<String, Object?>>> courses({String exam = 'ALL'}) async {
    final rows = await (await database).query('courses', orderBy: 'title');
    if (exam == 'ALL') return rows;
    return rows.where((row) => (jsonDecode(row['exam_tags'] as String) as List).contains(exam)).toList();
  }

  Future<List<Map<String, Object?>>> lessons({String exam = 'ALL'}) async {
    final db = await database;
    final rows = await db.query('lessons', orderBy: 'id');
    if (exam == 'ALL') return rows;
    return rows.where((row) {
      final tags = jsonDecode(row['exam_tags'] as String) as List;
      return tags.contains(exam);
    }).toList();
  }

  Future<void> recordReview(String vocabularyId, bool remembered) async {
    final db = await database;
    final now = DateTime.now();
    final existing = await db.query('vocabulary_reviews',
      where: 'vocabulary_id = ?', whereArgs: [vocabularyId], limit: 1);
    final old = existing.isEmpty ? <String, Object?>{} : existing.first;
    final reps = remembered ? ((old['repetitions'] as int? ?? 0) + 1) : 0;
    final oldInterval = old['interval_days'] as int? ?? 0;
    final interval = !remembered ? 1 : (reps == 1 ? 1 : reps == 2 ? 3 : (oldInterval * 2).clamp(1, 365));
    final ease = (old['ease'] as num?)?.toDouble() ?? 2.5;
    await db.insert('vocabulary_reviews', {
      'vocabulary_id': vocabularyId, 'repetitions': reps,
      'interval_days': interval, 'ease': ease,
      'due_at': now.add(Duration(days: interval)).toIso8601String(),
      'last_remembered': remembered ? 1 : 0,
      'review_count': (old['review_count'] as int? ?? 0) + 1,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> recordAttempt(String vocabularyId, String mode,
      String answer, bool correct) async {
    final db = await database;
    await db.insert('practice_attempts', {
      'vocabulary_id': vocabularyId, 'mode': mode, 'answer': answer,
      'correct': correct ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> completeLesson(String lessonId) async {
    final db = await database;
    await db.insert('lesson_completions', {
      'lesson_id': lessonId, 'completed_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, int>> summary() async {
    final db = await database;
    final words = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM vocabulary_reviews')) ?? 0;
    final due = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT COUNT(*) FROM vocabulary_reviews WHERE due_at <= ?", [DateTime.now().toIso8601String()])) ?? 0;
    final completed = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM lesson_completions')) ?? 0;
    final attempts = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM practice_attempts')) ?? 0;
    return {'tracked_words': words, 'currently_due': due,
      'lessons_completed': completed, 'practice_attempts': attempts};
  }

  Future<String> exportBackup() async {
    final db = await database;
    final payload = <String, dynamic>{'format': 'english-master-backup-v1',
      'exported_at': DateTime.now().toIso8601String()};
    for (final table in ['vocabulary_reviews','practice_attempts',
      'lesson_completions','app_settings']) {
      payload[table] = await db.query(table);
    }
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> importBackup(String json) async {
    final payload = jsonDecode(json) as Map<String, dynamic>;
    if (payload['format'] != 'english-master-backup-v1') {
      throw const FormatException('不支持的备份文件格式');
    }
    final db = await database;
    await db.transaction((txn) async {
      for (final table in ['vocabulary_reviews','practice_attempts',
        'lesson_completions','app_settings']) {
        final rows = payload[table];
        if (rows is! List) continue;
        for (final row in rows) {
          await txn.insert(table, Map<String, Object?>.from(row as Map),
            conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<Map<String, Object?>>> dueVocabulary({String exam = 'ALL'}) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT v.*, r.due_at, r.review_count
      FROM vocabulary v LEFT JOIN vocabulary_reviews r ON r.vocabulary_id = v.id
      WHERE r.vocabulary_id IS NULL OR r.due_at <= ?
      ORDER BY COALESCE(r.due_at, '') ASC, v.word COLLATE NOCASE
    ''', [DateTime.now().toIso8601String()]);
    if (exam == 'ALL') return rows;
    return rows.where((row) =>
      (jsonDecode(row['exam_tags'] as String) as List).contains(exam)).toList();
  }

  Future<List<Map<String, Object?>>> mistakes() async {
    final db = await database;
    return db.rawQuery('''
      SELECT v.*, COUNT(a.id) AS wrong_count
      FROM practice_attempts a JOIN vocabulary v ON v.id = a.vocabulary_id
      WHERE a.correct = 0 GROUP BY v.id ORDER BY wrong_count DESC, v.word
    ''');
  }

  Future<List<String>> completedLessonIds() async {
    final db = await database;
    final rows = await db.query('lesson_completions', columns: ['lesson_id']);
    return rows.map((row) => row['lesson_id'] as String).toList();
  }

  Future<Map<String, Object?>?> randomWord({String exam = 'ALL'}) async {
    final rows = await vocabulary(exam: exam);
    if (rows.isEmpty) return null;
    rows.shuffle();
    return rows.first;
  }

  Future<Map<String, Object?>> checkAnswer(String vocabularyId,
      String mode, String answer) async {
    final db = await database;
    final rows = await db.query('vocabulary',
      where: 'id = ?', whereArgs: [vocabularyId], limit: 1);
    if (rows.isEmpty) throw StateError('找不到该单词');
    final word = rows.first;
    final expected = mode == 'spelling'
      ? word['word'].toString().toLowerCase()
      : word['meaning'].toString().toLowerCase();
    final correct = expected == answer.trim().toLowerCase();
    await recordAttempt(vocabularyId, mode, answer, correct);
    return {'correct': correct, 'correct_answer':
      mode == 'spelling' ? word['word'] : word['meaning'],
      'example': word['example']};
  }

  Future<int> completedToday() async {
    final db = await database;
    final day = DateTime.now().toIso8601String().substring(0, 10);
    return Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM lesson_completions WHERE substr(completed_at,1,10)=?',
      [day])) ?? 0;
  }

}
