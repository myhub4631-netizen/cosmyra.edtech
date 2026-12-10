import 'package:flutter_test/flutter_test.dart';
import 'package:cosmyra_neet_jee/main.dart';

void main() {
  testWidgets('neet-jee.in App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const NeetJeeApp());
    expect(find.byType(NeetJeeApp), findsOneWidget);
  });
}
