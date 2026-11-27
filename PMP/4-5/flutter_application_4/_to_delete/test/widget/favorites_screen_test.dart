import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import 'package:flutter_application_4/bloc/task_bloc.dart';
import 'package:flutter_application_4/models/app_user.dart';
import 'package:flutter_application_4/models/task_model.dart';
import 'package:flutter_application_4/screens/favorites_screen.dart';
import 'package:flutter_application_4/services/firestore_task_repository.dart';

import '../mocks.mocks.dart';

/// Widget-тест FavoritesScreen (лабораторная №13, п.2) — покрывает Tap
/// (кнопка «Убрать из избранного»).
///
/// Состояние bloc здесь наполняется не ручными bloc.add(...), а через
/// стабы самих Firestore-потоков (watchTasks/watchFavoriteIds) — точно
/// так же, как TaskBloc получает данные в реальном приложении. Это
/// исключает всю категорию прошлых проблем с ручной синхронизацией
/// (stream.firstWhere, Future.delayed внутри FakeAsync, недостаточное
/// число pump()): дальше используется только pumpAndSettle(), который
/// сам прогоняет кадры, пока экран не перестанет перестраиваться.
void main() {
  const uid = 'uid-1';

  final task = Task(
    id: '1',
    ownerId: uid,
    title: 'Тестовая задача в избранном',
    date: '01 янв',
    linksCount: 0,
    commentsCount: 0,
    tags: const [],
    status: 'Complete',
  );

  late MockFirestoreTaskRepository repository;
  late MockAnalyticsService analytics;
  late TaskBloc taskBloc;

  setUp(() {
    repository = MockFirestoreTaskRepository();
    analytics = MockAnalyticsService();

    // Потоки сразу эмитят нужные данные (Stream.value), а не
    // Stream.empty() + ручные add(...) — TaskBloc подписывается на них
    // в своём конструкторе точно так же, как на реальные снимки
    // Firestore.
    when(repository.watchTasks()).thenAnswer(
      (_) => Stream.value(TaskSnapshot(tasks: [task], isFromCache: false)),
    );
    when(repository.watchFavoriteIds(any)).thenAnswer(
      (_) => Stream.value(<String>{'1'}),
    );
    when(repository.watchProfile(any)).thenAnswer(
      (_) => const Stream.empty(),
    );

    when(repository.toggleFavorite(uid, '1')).thenAnswer((_) async {});
    when(analytics.logFavoriteToggled('1', false)).thenAnswer((_) async {});

    taskBloc = TaskBloc(
      uid: uid,
      initialProfile: const AppUser(id: uid, name: 'Пользователь', role: UserRole.user),
      repository: repository,
      analytics: analytics,
    );
  });

  tearDown(() => taskBloc.close());

  testWidgets(
    'нажатие «Убрать из избранного» (Tap) вызывает repository.toggleFavorite',
    (tester) async {
      // ДИАГНОСТИКА (временно): проверяем сам стаб в изоляции, до
      // какого-либо участия TaskBloc/виджетов.
      final probe = <Set<String>>[];
      final probeSub = repository.watchFavoriteIds(uid).listen(probe.add);
      await Future<void>.delayed(Duration.zero);
      await probeSub.cancel();
      debugPrint('DEBUG probe watchFavoriteIds(uid) emitted: $probe');

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<TaskBloc>.value(
            value: taskBloc,
            child: const FavoritesScreen(),
          ),
        ),
      );
      debugPrint(
        'DEBUG after pumpWidget: status=${taskBloc.state.status} '
        'allTasks=${taskBloc.state.allTasks.map((t) => t.id).toList()} '
        'favoriteIds=${taskBloc.state.favoriteIds}',
      );

      // Даём обоим потокам (задачи + избранное) дойти до состояния и
      // перерисовать экран, сколько бы кадров/микрозадач для этого ни
      // потребовалось.
      await tester.pumpAndSettle();

      debugPrint(
        'DEBUG after pumpAndSettle: status=${taskBloc.state.status} '
        'allTasks=${taskBloc.state.allTasks.map((t) => t.id).toList()} '
        'favoriteIds=${taskBloc.state.favoriteIds} '
        'favoriteTasks=${taskBloc.state.favoriteTasks.length}',
      );
      debugPrint(
        'DEBUG found texts: '
        '${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).toList()}',
      );

      expect(find.text('Тестовая задача в избранном'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('remove_favorite_1')));
      await tester.pumpAndSettle();

      verify(repository.toggleFavorite(uid, '1')).called(1);
      verify(analytics.logFavoriteToggled('1', false)).called(1);
    },
  );
}
