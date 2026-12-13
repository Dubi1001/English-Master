import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:english_master/main.dart';

void main() {
  testWidgets('English Master renders its app shell while vocabulary loads', (tester) async {
    await tester.pumpWidget(const EnglishMasterApp());

    // The vocabulary API is intentionally not mocked here. The shell must
    // render independently while the first network request is in flight.
    expect(find.byType(VocabularyPage), findsOneWidget);
    expect(find.text('AI 陪练'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
