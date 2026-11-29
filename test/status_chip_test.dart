import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gearlog/core/theme.dart';
import 'package:gearlog/core/widgets.dart';

void main() {
  testWidgets('status chip shows label and icon, never colour alone', (tester) async {
    for (final s in ['ok', 'soon', 'overdue']) {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: StatusChip(s))));
      expect(find.byType(Icon), findsOneWidget);
      expect(find.text(StatusStyle.of(s, Brightness.light).label), findsOneWidget);
    }
  });
}
