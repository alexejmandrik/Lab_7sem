import 'package:equatable/equatable.dart';

import '../models/app_user.dart';
import '../models/task_model.dart';

/// Базовый класс всех событий, которые может обработать [TaskBloc].
abstract class TaskEvent extends Equatable {
  const TaskEvent();

  @override
  List<Object?> get props => [];
}

/// Запрашивает подписку на Firestore (коллекции `tasks`, `favorites`,
/// `users/{uid}`) для текущего сеанса пользователя.
class TasksSubscriptionRequested extends TaskEvent {
  const TasksSubscriptionRequested();
}

/// Внутреннее событие: пришёл новый снимок коллекции задач.
class TasksSnapshotReceived extends TaskEvent {
  final List<Task> tasks;
  final bool isFromCache;

  const TasksSnapshotReceived(this.tasks, this.isFromCache);

  @override
  List<Object?> get props => [tasks, isFromCache];
}

/// Внутреннее событие: пришёл новый набор id избранных задач.
class FavoritesSnapshotReceived extends TaskEvent {
  final Set<String> favoriteIds;

  const FavoritesSnapshotReceived(this.favoriteIds);

  @override
  List<Object?> get props => [favoriteIds];
}

/// Внутреннее событие: обновился профиль пользователя (роль и т.д.).
class ProfileSnapshotReceived extends TaskEvent {
  final AppUser? profile;

  const ProfileSnapshotReceived(this.profile);

  @override
  List<Object?> get props => [profile];
}

/// Внутреннее событие: ошибка одного из потоков Firestore.
class TasksErrorReceived extends TaskEvent {
  final String message;

  const TasksErrorReceived(this.message);

  @override
  List<Object?> get props => [message];
}

/// Пользователь выбрал фильтр (статус) списка задач.
class TaskFilterSelected extends TaskEvent {
  final String filter;

  const TaskFilterSelected(this.filter);

  @override
  List<Object?> get props => [filter];
}

/// Переключить признак «избранное» для задачи.
class TaskFavoriteToggled extends TaskEvent {
  final String taskId;

  const TaskFavoriteToggled(this.taskId);

  @override
  List<Object?> get props => [taskId];
}

/// Удалить задачу по идентификатору документа Firestore.
class TaskDeleted extends TaskEvent {
  final String taskId;

  const TaskDeleted(this.taskId);

  @override
  List<Object?> get props => [taskId];
}

/// Сохранить задачу: если `task.id == null` — создаётся новый документ
/// в Firestore (CREATE), иначе обновляется существующий (UPDATE).
class TaskSaved extends TaskEvent {
  final Task task;

  const TaskSaved(this.task);

  @override
  List<Object?> get props => [task];
}
