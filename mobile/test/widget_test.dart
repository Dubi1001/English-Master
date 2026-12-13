import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:english_master/main.dart';
import 'package:english_master/quiz_page.dart';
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
}
