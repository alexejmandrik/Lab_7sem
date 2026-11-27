import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import '../models/task_model.dart';

/// Репозиторий, полностью заменяющий Hive-хранение задач/избранного/
/// профилей пользователей на Cloud Firestore (лабораторная №11-12).
///
/// Офлайн-синхронизация: Firestore на мобильных платформах по умолчанию
/// включает дисковый кэш (offline persistence) — чтения и записи
/// работают даже без интернета, а после восстановления сети клиент
/// Firestore сам отправляет накопленные изменения на сервер. Здесь это
/// явно включается в [configurePersistence] и демонстрируется через
/// `snapshots().metadata.isFromCache` (см. [watchTasks]).
class FirestoreTaskRepository {
  FirestoreTaskRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _tasks =>
      _db.collection('tasks');

  CollectionReference<Map<String, dynamic>> get _favorites =>
      _db.collection('favorites');

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// Включить персистентный офлайн-кэш (на мобильных платформах включён
  /// по умолчанию, но указываем явно — это и есть то самое «настроить»
  /// из условия лабораторной).
  static void configurePersistence() {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  }

  /// Поток всех задач. `includeMetadataChanges: true` нужен, чтобы отличать
  /// данные, пришедшие из локального кэша (офлайн), от подтверждённых
  /// сервером — это и есть демонстрация офлайн-режима и синхронизации.
  Stream<TaskSnapshot> watchTasks() {
    return _tasks
        .orderBy('updatedAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      final tasks = snapshot.docs.map(Task.fromFirestore).toList();
      return TaskSnapshot(tasks: tasks, isFromCache: snapshot.metadata.isFromCache);
    });
  }

  Stream<Set<String>> watchFavoriteIds(String uid) {
    return _favorites.where('uid', isEqualTo: uid).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => doc.data()['taskId'] as String)
              .toSet(),
        );
  }

  // --- CRUD по задачам -----------------------------------------------

  Future<void> createTask(Task task) async {
    await _tasks.add(task.toFirestoreMap()
      ..['createdAt'] = FieldValue.serverTimestamp());
  }

  Future<void> updateTask(String taskId, Task task) async {
    await _tasks.doc(taskId).update(task.toFirestoreMap());
  }

  Future<void> deleteTask(String taskId) async {
    await _tasks.doc(taskId).delete();
  }

  // --- Избранное --------------------------------------------------------

  String _favoriteDocId(String uid, String taskId) => '${uid}_$taskId';

  Future<bool> isFavorite(String uid, String taskId) async {
    final doc = await _favorites.doc(_favoriteDocId(uid, taskId)).get();
    return doc.exists;
  }

  Future<void> toggleFavorite(String uid, String taskId) async {
    final ref = _favorites.doc(_favoriteDocId(uid, taskId));
    final doc = await ref.get();

    if (doc.exists) {
      await ref.delete();
    } else {
      await ref.set({
        'uid': uid,
        'taskId': taskId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // --- Профиль пользователя ---------------------------------------------

  Future<AppUser?> fetchProfile(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromFirestore(uid, doc.data()!);
  }

  Stream<AppUser?> watchProfile(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return AppUser.fromFirestore(uid, doc.data()!);
    });
  }

  /// Создаёт профиль при первом входе, если его ещё нет. Роль по
  /// умолчанию — обычный пользователь; повышение до admin/manager
  /// выполняется вручную через консоль Firestore (это намеренное
  /// упрощение для лабораторной работы — отдельного UI управления
  /// ролями в задании не требуется, а Security Rules запрещают
  /// пользователю менять себе роль самостоятельно).
  Future<AppUser> ensureProfile({
    required String uid,
    required String? email,
    required String? displayName,
  }) async {
    final existing = await fetchProfile(uid);
    if (existing != null) return existing;

    final profile = AppUser(
      id: uid,
      name: displayName?.isNotEmpty == true ? displayName! : (email ?? 'Пользователь'),
      role: UserRole.user,
      email: email,
    );

    await _users.doc(uid).set({
      ...profile.toFirestoreMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    return profile;
  }
}

/// Пара «список задач + признак, что данные показаны из локального
/// офлайн-кэша, а не подтверждены сервером».
class TaskSnapshot {
  final List<Task> tasks;
  final bool isFromCache;

  const TaskSnapshot({required this.tasks, required this.isFromCache});
}
