import 'package:flutter_test/flutter_test.dart';
import 'package:english_master/main.dart';

void main() {
  testWidgets('English Master renders the vocabulary learning app', (tester) async {
    await tester.pumpWidget(const EnglishMasterApp());
    expect(find.byType(VocabularyPage), findsOneWidget);
  });
}
