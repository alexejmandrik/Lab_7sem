import 'package:equatable/equatable.dart';

import '../models/app_user.dart';
import '../models/task_model.dart';

/// Статус загрузки списка задач: демонстрирует асинхронные
/// переходы loading -> success / error, как того требует задание.
enum TaskStatus { initial, loading, success, failure }

/// Статус последнего «действия» (сохранение/удаление задачи,
/// переключение избранного). Отдельный статус нужен, чтобы экраны
/// могли реагировать на side-effects (навигация, снекбары) через
/// BlocListener, не путая их с обновлением самого списка задач.
enum TaskActionStatus { idle, inProgress, success, failure }

/// Какое именно действие сейчас отражено в [TaskActionStatus].
enum TaskActionKind { none, favoriteToggled, taskDeleted, taskSaved }

/// Неизменяемое состояние экрана задач. Данные приходят из Cloud
/// Firestore (коллекции `tasks`, `favorites`, `users/{uid}`) —
/// полная замена Hive-хранилища лабораторной №10/№9.
class TaskState extends Equatable {
  static const List<String> filters = ['Complete', 'To Do', 'In Review'];

  final TaskStatus status;
  final List<Task> allTasks;
  final String selectedFilter;
  final Set<String> favoriteIds;
  final AppUser? currentUser;

  /// true — последний снимок пришёл из локального офлайн-кэша
  /// Firestore, а не подтверждён сервером (демонстрация работы без
  /// интернета из условия лабораторной №11-12).
  final bool isFromCache;

  final String? errorMessage;

  final TaskActionStatus actionStatus;
  final TaskActionKind actionKind;
  final String? actionMessage;

  const TaskState({
    this.status = TaskStatus.initial,
    this.allTasks = const [],
    this.selectedFilter = 'Complete',
    this.favoriteIds = const {},
    this.currentUser,
    this.isFromCache = false,
    this.errorMessage,
    this.actionStatus = TaskActionStatus.idle,
    this.actionKind = TaskActionKind.none,
    this.actionMessage,
  });

  List<Task> get filteredTasks =>
      allTasks.where((task) => task.status == selectedFilter).toList();

  int countFor(String filter) =>
      allTasks.where((task) => task.status == filter).length;

  bool isFavorite(String taskId) => favoriteIds.contains(taskId);

  List<Task> get favoriteTasks =>
      allTasks.where((task) => favoriteIds.contains(task.id)).toList();

  bool get canManage => currentUser?.canManageTasks ?? false;

  bool get isLoading => status == TaskStatus.loading;

  TaskState copyWith({
    TaskStatus? status,
    List<Task>? allTasks,
    String? selectedFilter,
    Set<String>? favoriteIds,
    AppUser? currentUser,
    bool clearUser = false,
    bool? isFromCache,
    String? errorMessage,
    bool clearError = false,
    TaskActionStatus? actionStatus,
    TaskActionKind? actionKind,
    String? actionMessage,
  }) {
    return TaskState(
      status: status ?? this.status,
      allTasks: allTasks ?? this.allTasks,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      favoriteIds: favoriteIds ?? this.favoriteIds,
      currentUser: clearUser ? null : (currentUser ?? this.currentUser),
      isFromCache: isFromCache ?? this.isFromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionStatus: actionStatus ?? this.actionStatus,
      actionKind: actionKind ?? this.actionKind,
      actionMessage: actionMessage ?? this.actionMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        allTasks,
        selectedFilter,
        favoriteIds,
        currentUser,
        isFromCache,
        errorMessage,
        actionStatus,
        actionKind,
        actionMessage,
      ];
}
