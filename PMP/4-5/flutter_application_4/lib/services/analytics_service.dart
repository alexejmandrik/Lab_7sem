import 'package:firebase_analytics/firebase_analytics.dart';

/// Обёртка над Firebase Analytics с именованными методами для каждого
/// события, которое требуется продемонстрировать в лабораторной
/// №11-12 (минимум 5 различных событий).
class AnalyticsService {
  AnalyticsService({FirebaseAnalytics? analytics})
      : _analytics = analytics ?? FirebaseAnalytics.instance;

  final FirebaseAnalytics _analytics;

  FirebaseAnalyticsObserver get navigatorObserver =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  /// 1. Вход в приложение.
  Future<void> logLogin(String method) => _analytics.logLogin(loginMethod: method);

  /// 2. Регистрация нового пользователя.
  Future<void> logSignUp(String method) => _analytics.logSignUp(signUpMethod: method);

  /// 3. Создание новой задачи.
  Future<void> logTaskCreated(String taskTitle) => _analytics.logEvent(
        name: 'task_created',
        parameters: {'title': taskTitle},
      );

  /// 4. Удаление задачи.
  Future<void> logTaskDeleted(String taskId) => _analytics.logEvent(
        name: 'task_deleted',
        parameters: {'task_id': taskId},
      );

  /// 5. Переключение «избранного».
  Future<void> logFavoriteToggled(String taskId, bool isFavoriteNow) =>
      _analytics.logEvent(
        name: 'favorite_toggled',
        parameters: {'task_id': taskId, 'is_favorite': isFavoriteNow},
      );

  /// Доп. событие: смена статуса задачи через форму.
  Future<void> logTaskStatusChanged(String taskId, String status) =>
      _analytics.logEvent(
        name: 'task_status_changed',
        parameters: {'task_id': taskId, 'status': status},
      );

  /// Доп. событие: выход из аккаунта.
  Future<void> logLogout() => _analytics.logEvent(name: 'logout');
}
