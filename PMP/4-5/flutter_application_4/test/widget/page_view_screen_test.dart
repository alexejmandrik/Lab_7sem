import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_4/screens/page_view_screen.dart';

void main() {
  testWidgets(
    'свайп (Drag) по PageView переключает отображаемую страницу',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PageViewScreen()));

      expect(find.text('Первая страница'), findsOneWidget);
      expect(find.text('Вторая страница'), findsNothing);

      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Вторая страница'), findsOneWidget);
      expect(find.text('Первая страница'), findsNothing);
    },
  );
}
