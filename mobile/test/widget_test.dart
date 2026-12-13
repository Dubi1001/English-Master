import 'package:flutter_test/flutter_test.dart';
import 'package:english_master/main.dart';

void main() {
  testWidgets('English Master opens the vocabulary home screen', (tester) async {
    await tester.pumpWidget(const EnglishMasterApp());

    expect(find.byType(VocabularyPage), findsOneWidget);
    expect(find.text('单词小星球'), findsOneWidget);
    expect(find.text('每天一点点，英语进步多一点 ✨'), findsOneWidget);
  });
}
