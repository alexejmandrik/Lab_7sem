import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/app_user.dart';
import '../services/analytics_service.dart';
import '../services/firestore_task_repository.dart';
import 'task_event.dart';
import 'task_state.dart';

/// BLoC, управляющий общим (разделяемым) состоянием задач текущего
/// пользователя. Источник данных — Cloud Firestore (лабораторная
/// №11-12): коллекции `tasks`, `favorites`, `users/{uid}`.
///
/// Архитектурно это прямое продолжение `TaskBloc` из лабораторной
/// №10 — тот же контракт Event -> Bloc -> State, изменился только
/// источник данных (Hive -> Firestore). Bloc создаётся на уровень
/// выше (см. main.dart/AuthGate) один раз на сессию аутентифицированного
/// пользователя — уже зная uid и профиль, полученные от AuthBloc.
class TaskBloc extends Bloc<TaskEvent, TaskState> {
  TaskBloc({
    required String uid,
    required AppUser initialProfile,
    FirestoreTaskRepository? repository,
    AnalyticsService? analytics,
  })  : _uid = uid,
        _repository = repository ?? FirestoreTaskRepository(),
        _analytics = analytics ?? AnalyticsService(),
        super(TaskState(currentUser: initialProfile)) {
    on<TasksSubscriptionRequested>(_onSubscriptionRequested);
    on<TasksSnapshotReceived>(_onTasksSnapshot);
    on<FavoritesSnapshotReceived>(_onFavoritesSnapshot);
    on<ProfileSnapshotReceived>(_onProfileSnapshot);
    on<TasksErrorReceived>(_onErrorReceived);
    on<TaskFilterSelected>(_onFilterSelected);
    on<TaskFavoriteToggled>(_onFavoriteToggled);
    on<TaskDeleted>(_onTaskDeleted);
    on<TaskSaved>(_onTaskSaved);

    // Мост между потоками Firestore и событиями BLoC — тот же приём,
    // что и подписка на Hive ValueListenable в лабораторной №10.
    _tasksSub = _repository.watchTasks().listen(
      (snapshot) => add(TasksSnapshotReceived(snapshot.tasks, snapshot.isFromCache)),
      onError: (e) => add(TasksErrorReceived('Ошибка загрузки задач: $e')),
    );

    _favoritesSub = _repository.watchFavoriteIds(_uid).listen(
      (ids) => add(FavoritesSnapshotReceived(ids)),
      // Без onError ошибка (например, permission-denied при разлогине,
      // пока этот Bloc ещё не успел закрыться) улетает необработанной
      // в зону — как и у watchTasks() выше.
      onError: (e) => add(TasksErrorReceived('Ошибка загрузки избранного: $e')),
    );

    _profileSub = _repository.watchProfile(_uid).listen(
      (profile) => add(ProfileSnapshotReceived(profile)),
      onError: (e) => add(TasksErrorReceived('Ошибка загрузки профиля: $e')),
    );
  }

  final String _uid;
  final FirestoreTaskRepository _repository;
  final AnalyticsService _analytics;

  late final StreamSubscription<TaskSnapshot> _tasksSub;
  late final StreamSubscription<Set<String>> _favoritesSub;
  late final StreamSubscription<AppUser?> _profileSub;

  void _onSubscriptionRequested(
    TasksSubscriptionRequested event,
    Emitter<TaskState> emit,
  ) {
    emit(state.copyWith(status: TaskStatus.loading));
  }

  void _onTasksSnapshot(TasksSnapshotReceived event, Emitter<TaskState> emit) {
    emit(
      state.copyWith(
        status: TaskStatus.success,
        allTasks: event.tasks,
        isFromCache: event.isFromCache,
        clearError: true,
      ),
    );
  }

  void _onFavoritesSnapshot(
    FavoritesSnapshotReceived event,
    Emitter<TaskState> emit,
  ) {
    emit(state.copyWith(favoriteIds: event.favoriteIds));
  }

  void _onProfileSnapshot(
    ProfileSnapshotReceived event,
    Emitter<TaskState> emit,
  ) {
    if (event.profile == null) {
      emit(state.copyWith(clearUser: true));
    } else {
      emit(state.copyWith(currentUser: event.profile));
    }
  }

  void _onErrorReceived(TasksErrorReceived event, Emitter<TaskState> emit) {
    emit(state.copyWith(status: TaskStatus.failure, errorMessage: event.message));
  }

  void _onFilterSelected(TaskFilterSelected event, Emitter<TaskState> emit) {
    if (!TaskState.filters.contains(event.filter) ||
        event.filter == state.selectedFilter) {
      return;
    }
    emit(state.copyWith(selectedFilter: event.filter));
  }

  Future<void> _onFavoriteToggled(
    TaskFavoriteToggled event,
    Emitter<TaskState> emit,
  ) async {
    final wasFavorite = state.isFavorite(event.taskId);

    emit(
      state.copyWith(
        actionStatus: TaskActionStatus.inProgress,
        actionKind: TaskActionKind.favoriteToggled,
      ),
    );

    try {
      await _repository.toggleFavorite(_uid, event.taskId);
      await _analytics.logFavoriteToggled(event.taskId, !wasFavorite);

      emit(
        state.copyWith(
          actionStatus: TaskActionStatus.success,
          actionKind: TaskActionKind.favoriteToggled,
          actionMessage:
              wasFavorite ? 'Убрано из избранного' : 'Добавлено в избранное',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          actionStatus: TaskActionStatus.failure,
          actionKind: TaskActionKind.favoriteToggled,
          actionMessage: 'Не удалось изменить избранное: $e',
        ),
      );
    }
  }

  Future<void> _onTaskDeleted(
    TaskDeleted event,
    Emitter<TaskState> emit,
  ) async {
    emit(
      state.copyWith(
        actionStatus: TaskActionStatus.inProgress,
        actionKind: TaskActionKind.taskDeleted,
      ),
    );

    try {
      await _repository.deleteTask(event.taskId);
      await _analytics.logTaskDeleted(event.taskId);

      emit(
        state.copyWith(
          actionStatus: TaskActionStatus.success,
          actionKind: TaskActionKind.taskDeleted,
          actionMessage: 'Задача удалена',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          actionStatus: TaskActionStatus.failure,
          actionKind: TaskActionKind.taskDeleted,
          actionMessage: 'Не удалось удалить задачу: $e',
        ),
      );
    }
  }

  Future<void> _onTaskSaved(TaskSaved event, Emitter<TaskState> emit) async {
    emit(
      state.copyWith(
        actionStatus: TaskActionStatus.inProgress,
        actionKind: TaskActionKind.taskSaved,
      ),
    );

    try {
      final task = event.task;

      if (task.id == null) {
        await _repository.createTask(task.copyWith(ownerId: _uid));
        await _analytics.logTaskCreated(task.title);
      } else {
        await _repository.updateTask(task.id!, task);
        await _analytics.logTaskStatusChanged(task.id!, task.status);
      }

      emit(
        state.copyWith(
          actionStatus: TaskActionStatus.success,
          actionKind: TaskActionKind.taskSaved,
          actionMessage: 'Задача сохранена',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          actionStatus: TaskActionStatus.failure,
          actionKind: TaskActionKind.taskSaved,
          actionMessage: 'Не удалось сохранить задачу: $e',
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _tasksSub.cancel();
    _favoritesSub.cancel();
    _profileSub.cancel();
    return super.close();
  }
}
