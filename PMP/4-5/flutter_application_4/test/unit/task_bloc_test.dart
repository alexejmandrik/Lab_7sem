import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import 'package:flutter_application_4/bloc/task_bloc.dart';
import 'package:flutter_application_4/bloc/task_event.dart';
import 'package:flutter_application_4/bloc/task_state.dart';
import 'package:flutter_application_4/models/app_user.dart';
import 'package:flutter_application_4/models/task_model.dart';
import 'package:flutter_application_4/services/firestore_task_repository.dart';

import '../mocks.mocks.dart';

void main() {
  const uid = 'test-uid';
  const profile = AppUser(id: uid, name: 'Тест Тестов', role: UserRole.admin);

  late MockFirestoreTaskRepository repository;
  late MockAnalyticsService analytics;

  Task sampleTask({String? id, String status = 'To Do'}) => Task(
        id: id,
        ownerId: uid,
        title: 'Тестовая задача',
        date: '01 янв',
        linksCount: 0,
        commentsCount: 0,
        tags: const [],
        status: status,
      );

  setUp(() {
    repository = MockFirestoreTaskRepository();
    analytics = MockAnalyticsService();

    when(repository.watchTasks())
        .thenAnswer((_) => const Stream<TaskSnapshot>.empty());
    when(repository.watchFavoriteIds(uid))
        .thenAnswer((_) => const Stream<Set<String>>.empty());
    when(repository.watchProfile(uid))
        .thenAnswer((_) => const Stream<AppUser?>.empty());
  });

  TaskBloc buildBloc() => TaskBloc(
        uid: uid,
        initialProfile: profile,
        repository: repository,
        analytics: analytics,
      );

  group('TaskBloc', () {
    test(
      'TasksSnapshotReceived переводит статус в success и заполняет allTasks',
      () async {
        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(TasksSnapshotReceived([sampleTask(id: '1')], true));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, TaskStatus.success);
        expect(bloc.state.allTasks.length, 1);
        expect(bloc.state.isFromCache, true);
      },
    );

    test(
      'TaskFavoriteToggled вызывает repository.toggleFavorite и '
      'analytics.logFavoriteToggled, завершаясь статусом success',
      () async {
        when(repository.toggleFavorite(uid, '1')).thenAnswer((_) async {});
        when(analytics.logFavoriteToggled('1', true))
            .thenAnswer((_) async {});

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const TaskFavoriteToggled('1'));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.actionStatus, TaskActionStatus.success);
        expect(bloc.state.actionMessage, 'Добавлено в избранное');
        verify(repository.toggleFavorite(uid, '1')).called(1);
        verify(analytics.logFavoriteToggled('1', true)).called(1);
      },
    );

    test(
      'TaskSaved с новой задачей (id == null) создаёт задачу через '
      'repository.createTask с проставленным ownerId',
      () async {
        when(repository.createTask(any)).thenAnswer((_) async {});
        when(analytics.logTaskCreated(any)).thenAnswer((_) async {});

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(TaskSaved(sampleTask()));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.actionStatus, TaskActionStatus.success);
        final captured =
            verify(repository.createTask(captureAny)).captured.single as Task;
        expect(captured.ownerId, uid);
        expect(captured.title, 'Тестовая задача');
        verify(analytics.logTaskCreated('Тестовая задача')).called(1);
        verifyNever(repository.updateTask(any, any));
      },
    );
  });
}
