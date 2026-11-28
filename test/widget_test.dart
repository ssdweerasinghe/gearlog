import 'package:flutter_test/flutter_test.dart';
import 'package:gearlog_application/main.dart';

void main() {
  testWidgets('GearLog opens on the sign-in screen', (tester) async {
    await tester.pumpWidget(const GearLogApp());
    expect(find.text('Welcome to GearLog'), findsOneWidget);
  });
}
