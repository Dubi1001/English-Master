import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:english_master/main.dart';
import 'package:english_master/quiz_page.dart';
import 'package:english_master/spelling_page.dart';
import 'package:english_master/learning_resources_page.dart';
import 'package:english_master/context_cloze_page.dart';
import 'package:english_master/learning_stats_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('English Master renders its app shell while vocabulary loads', (tester) async {
    await tester.pumpWidget(const EnglishMasterApp());

    // The vocabulary API is intentionally not mocked here. The shell must
    // render independently while the first network request is in flight.
    expect(find.byType(VocabularyPage), findsOneWidget);
    expect(find.text('AI 陪练'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
  testWidgets('Vocabulary quiz shows exam selection before starting', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: VocabularyQuizPage()));
    await tester.pump();
    expect(find.text('词义闯关'), findsNWidgets(2));
    expect(find.text('开始 10 题挑战'), findsOneWidget);
    expect(find.text('英语四级'), findsOneWidget);
  });
  testWidgets('Spelling practice shows exam selection before starting', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SpellingPracticePage()));
    await tester.pump();
    expect(find.text('拼写听写'), findsOneWidget);
    expect(find.text('听发音，拼单词'), findsOneWidget);
    expect(find.text('开始听写'), findsOneWidget);
    expect(find.text('英语四级'), findsOneWidget);
  });

  testWidgets('Context cloze practice offers exam selection before starting', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ContextClozePage()));
    await tester.pump();
    expect(find.text('语境填空挑战'), findsOneWidget);
    expect(find.text('把单词放进真实语境'), findsOneWidget);
    expect(find.text('开始语境挑战'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
  });

  testWidgets('Bilibili learning resources list CET courses', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LearningResourcesPage()));
    expect(find.text('B站四六级学习资源'), findsOneWidget);
    expect(find.text('四级高频词汇精讲'), findsOneWidget);
    expect(find.text('六级词汇中英文循环朗读'), findsOneWidget);
    expect(find.text('四六级语境记忆词汇课'), findsOneWidget);
  });

  testWidgets('Learning statistics dashboard renders exam categories', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LearningStatsPage()));
    await tester.pumpAndSettle();
    expect(find.text('学习数据'), findsOneWidget);
    expect(find.text('累计掌握'), findsOneWidget);
    expect(find.text('英语四级'), findsOneWidget);
    expect(find.text('英语六级'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('雅思'), 250, scrollable: find.byType(Scrollable).last);
    expect(find.text('雅思'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('托福'), 250, scrollable: find.byType(Scrollable).last);
    expect(find.text('托福'), findsOneWidget);
  });
}
