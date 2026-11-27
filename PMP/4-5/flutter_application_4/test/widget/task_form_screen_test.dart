import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import 'package:flutter_application_4/bloc/task_bloc.dart';
import 'package:flutter_application_4/models/app_user.dart';
import 'package:flutter_application_4/models/task_model.dart';
import 'package:flutter_application_4/screens/task_form_screen.dart';

import '../mocks.mocks.dart';

void main() {
  const uid = 'uid-1';
  late MockFirestoreTaskRepository repository;
  late MockAnalyticsService analytics;
  late TaskBloc taskBloc;

  setUp(() {
    repository = MockFirestoreTaskRepository();
    analytics = MockAnalyticsService();

    when(repository.watchTasks())
        .thenAnswer((_) => const Stream.empty());
    when(repository.watchFavoriteIds(any))
        .thenAnswer((_) => const Stream.empty());
    when(repository.watchProfile(any))
        .thenAnswer((_) => const Stream.empty());

    taskBloc = TaskBloc(
      uid: uid,
      initialProfile: const AppUser(id: uid, name: 'Админ', role: UserRole.admin),
      repository: repository,
      analytics: analytics,
    );
  });

  tearDown(() => taskBloc.close());

  testWidgets(
    'заполнение формы (enterText) и нажатие «Сохранить» (Tap) создаёт '
    'новую задачу через repository.createTask',
    (tester) async {
      when(repository.createTask(any)).thenAnswer((_) async {});
      when(analytics.logTaskCreated(any)).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<TaskBloc>.value(
            value: taskBloc,
            child: const TaskFormScreen(),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('task_form_title_field')),
        'Новая задача из теста',
      );
      await tester.enterText(
        find.byKey(const Key('task_form_date_field')),
        '01 мар',
      );
      await tester.enterText(
        find.byKey(const Key('task_form_links_field')),
        '2',
      );
      await tester.enterText(
        find.byKey(const Key('task_form_comments_field')),
        '0',
      );

      await tester.tap(find.byKey(const Key('task_form_save_button')));
      await tester.pump();

      final captured =
          verify(repository.createTask(captureAny)).captured.single as Task;
      expect(captured.title, 'Новая задача из теста');
      expect(captured.date, '01 мар');
      expect(captured.linksCount, 2);
      expect(captured.ownerId, uid);
    },
  );
}
