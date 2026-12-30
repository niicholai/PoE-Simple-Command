import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:psc/main.dart';

void main() {
  testWidgets('app displays the PoE Simple Command title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PscApp());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.title, PscApp.title);
    expect(find.text('PoE Simple Command'), findsWidgets);
  });
}
