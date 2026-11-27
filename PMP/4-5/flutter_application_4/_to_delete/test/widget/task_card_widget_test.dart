import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_4/models/task_model.dart';
import 'package:flutter_application_4/widgets/task_card_widget.dart';

/// Widget-тест TaskCardWidget (лабораторная №13, п.2) — покрывает Tap.
void main() {
  testWidgets('нажатие (Tap) на карточку задачи вызывает onTap', (
    tester,
  ) async {
    var tapped = false;
    final task = Task(
      title: 'Карточка задачи',
      date: '01 янв',
      linksCount: 1,
      commentsCount: 2,
      tags: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskCardWidget(task: task, onTap: () => tapped = true),
        ),
      ),
    );

    expect(find.text('Карточка задачи'), findsOneWidget);

    await tester.tap(find.byType(TaskCardWidget));
    await tester.pump();

    expect(tapped, isTrue);
  });
}
