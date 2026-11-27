import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_4/models/task_model.dart';
import 'package:flutter_application_4/widgets/task_card_widget.dart';

void main() {
  testWidgets(
    'нажатие (Tap) на карточку задачи вызывает переданный onTap',
    (tester) async {
      var tapped = false;

      final task = Task(
        title: 'Тестовая задача',
        tags: const [],
        date: '01 янв',
        linksCount: 2,
        commentsCount: 3,
        status: 'Complete',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TaskCardWidget(
              task: task,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Тестовая задача'), findsOneWidget);
      expect(tapped, isFalse);

      await tester.tap(find.byType(TaskCardWidget));
      await tester.pump();

      expect(tapped, isTrue);
    },
  );
}
