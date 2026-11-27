import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';

/// Firebase Remote Config: управляет функциональностью приложения без
/// пересборки — в рамках задания лабораторной №11-12:
///  - `like_button_enabled` — включает/выключает кнопку «избранное»
///    (сердечко) на карточках задач;
///  - `accent_color_hex` — меняет акцентный цвет одного из блоков
///    интерфейса (строка вида "FF8A2BE2" в формате ARGB).
///
/// Значения можно поменять в Firebase Console -> Remote Config и
/// выполнить Publish — при следующем запуске (или вызове [refresh])
/// приложение подхватит новые значения без установки нового APK.
class RemoteConfigService {
  RemoteConfigService({FirebaseRemoteConfig? remoteConfig})
      : _remoteConfig = remoteConfig ?? FirebaseRemoteConfig.instance;

  /// Простой singleton для прямого чтения значений из виджетов
  /// (кнопка «лайк», цвет блока) без BLoC/DI-прокладки.
  static final RemoteConfigService instance = RemoteConfigService();

  final FirebaseRemoteConfig _remoteConfig;

  static const _keyLikeButtonEnabled = 'like_button_enabled';
  static const _keyAccentColorHex = 'accent_color_hex';

  static const _defaultAccentColorHex = 'FFE8D7FF'; // текущий цвет из UI

  Future<void> init() async {
    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(minutes: 1),
      ),
    );

    await _remoteConfig.setDefaults({
      _keyLikeButtonEnabled: true,
      _keyAccentColorHex: _defaultAccentColorHex,
    });

    try {
      await _remoteConfig.fetchAndActivate();
    } catch (_) {
      // Нет сети / не удалось получить конфигурацию — остаёмся на
      // значениях по умолчанию (или на последних успешно полученных,
      // которые Remote Config кеширует локально самостоятельно).
    }
  }

  bool get isLikeButtonEnabled =>
      _remoteConfig.getBool(_keyLikeButtonEnabled);

  Color get accentColor {
    final hex = _remoteConfig.getString(_keyAccentColorHex);
    return _parseColor(hex) ?? const Color(0xFFE8D7FF);
  }

  /// Поток обновлений: срабатывает, когда в консоли опубликовали
  /// новые значения параметров (реальное время, без перезапуска).
  Stream<void> get onConfigUpdated {
    return _remoteConfig.onConfigUpdated.asyncMap((_) async {
      await _remoteConfig.activate();
    });
  }

  Future<void> refresh() async {
    await _remoteConfig.fetchAndActivate();
  }

  Color? _parseColor(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length != 8) return null;
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return null;
    return Color(value);
  }
}
