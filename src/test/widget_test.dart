import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/main.dart';

void main() {
  testWidgets('FreshGuardApp renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const FreshGuardApp());

    expect(find.text('Enter FreshGuard (UI-01 Placeholder)'), findsOneWidget);
  });
}
