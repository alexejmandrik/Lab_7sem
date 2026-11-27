import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

/// Статус присутствия пользователя: online/offline + время последней
/// активности. Хранится в Firebase Realtime Database (а не в Firestore) —
/// это отдельное требование лабораторной №11-12.
///
/// Классическая схема Firebase «presence»: как только клиент теряет
/// соединение (закрытие приложения, потеря сети, убийство процесса),
/// сервер Realtime Database сам выполняет заранее запланированную
/// операцию [onDisconnect], поэтому статус «offline» выставляется
/// даже если приложение не успело корректно завершиться.
class PresenceService {
  PresenceService({FirebaseDatabase? database})
      : _db = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  StreamSubscription<DatabaseEvent>? _connectedSub;

  DatabaseReference _statusRef(String uid) =>
      _db.ref('status/$uid');

  /// Начать отслеживание присутствия текущего пользователя.
  /// Подписывается на спец-путь `.info/connected`, который Realtime
  /// Database обновляет сама при каждом (пере)подключении клиента.
  void goOnline(String uid) {
    // Если уже была активная подписка (например, для предыдущего
    // пользователя на этом же устройстве) — отменяем её первой, иначе
    // при смене аккаунта она продолжит писать статус под чужим uid.
    _connectedSub?.cancel();

    final connectedRef = _db.ref('.info/connected');
    final statusRef = _statusRef(uid);

    _connectedSub = connectedRef.onValue.listen((event) async {
      final connected = event.snapshot.value == true;
      if (!connected) return;

      try {
        // Пока соединение живо — на отключение сервер сам поставит offline.
        await statusRef.onDisconnect().set({
          'online': false,
          'lastActive': ServerValue.timestamp,
        });

        await statusRef.set({
          'online': true,
          'lastActive': ServerValue.timestamp,
        });
      } catch (_) {
        // Между самим событием "соединение восстановлено" и этими
        // await могла произойти смена пользователя (stopTracking()
        // отменяет подписку, но не прерывает уже стартовавший
        // callback) — тогда запись под старым uid будет отклонена
        // Security Rules (permission-denied). Это ожидаемо: подписка
        // для актуального uid, если он есть, уже создана отдельным
        // вызовом goOnline(), так что эту попытку можно просто
        // проигнорировать, а не ронять приложение необработанным
        // исключением.
      }
    });
  }

  /// Останавливает отслеживание присутствия (отменяет подписку на
  /// `.info/connected`). Обязательно вызывать при выходе из аккаунта:
  /// без этого подписка переживает logout, и при следующем изменении
  /// состояния соединения (например, реконнект Realtime Database
  /// после смены токена аутентификации) она попытается писать статус
  /// под уже недействительным uid — Security Rules это отклонят
  /// (permission-denied), и исключение всплывёт асинхронно, уже после
  /// выхода из аккаунта.
  void stopTracking() {
    _connectedSub?.cancel();
    _connectedSub = null;
  }

  /// Явно пометить пользователя offline (например, при выходе из
  /// аккаунта — не дожидаясь разрыва соединения).
  Future<void> goOffline(String uid) async {
    await _statusRef(uid).set({
      'online': false,
      'lastActive': ServerValue.timestamp,
    });
  }

  /// Поток статуса присутствия указанного пользователя — для экрана
  /// профиля (online/offline + «последняя активность»).
  Stream<PresenceStatus> watchStatus(String uid) {
    return _statusRef(uid).onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) {
        return const PresenceStatus(online: false, lastActive: null);
      }

      final map = Map<String, dynamic>.from(raw);
      final online = map['online'] == true;
      final lastActiveMs = map['lastActive'];

      DateTime? lastActive;
      if (lastActiveMs is int) {
        lastActive = DateTime.fromMillisecondsSinceEpoch(lastActiveMs);
      }

      return PresenceStatus(online: online, lastActive: lastActive);
    });
  }
}

class PresenceStatus {
  final bool online;
  final DateTime? lastActive;

  const PresenceStatus({required this.online, required this.lastActive});
}
