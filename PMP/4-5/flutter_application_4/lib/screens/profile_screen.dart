import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../services/presence_service.dart';

/// Экран с информацией о текущем пользователе: email, роль, провайдер
/// входа, статус присутствия (online/offline + последняя активность,
/// Realtime Database) и токен устройства для теста Firebase Messaging.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuthBloc>().state;
    final user = state.firebaseUser;
    final profile = state.profile;
    final uid = user?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Профиль')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: Colors.purple.shade100,
            child: const Icon(Icons.person, size: 36, color: Colors.purple),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              profile?.name ?? user?.displayName ?? 'Без имени',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 24),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: const Text('Email'),
                  subtitle: Text(user?.email ?? '—'),
                ),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('UID'),
                  subtitle: Text(uid ?? '—'),
                ),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Провайдер входа'),
                  subtitle: Text(state.providerLabel),
                ),
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings_outlined),
                  title: const Text('Роль'),
                  subtitle: Text(profile?.roleName ?? '—'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (uid != null)
            Card(
              child: StreamBuilder<PresenceStatus>(
                stream: PresenceService().watchStatus(uid),
                builder: (context, snapshot) {
                  final status = snapshot.data;
                  final online = status?.online ?? false;
                  final lastActive = status?.lastActive;

                  return ListTile(
                    leading: Icon(
                      Icons.circle,
                      color: online ? Colors.green : Colors.grey,
                      size: 16,
                    ),
                    title: Text(online ? 'Онлайн' : 'Не в сети'),
                    subtitle: Text(
                      lastActive == null
                          ? 'Последняя активность неизвестна'
                          : 'Последняя активность: ${lastActive.toLocal()}',
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Токен устройства (Firebase Messaging)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Скопируйте и вставьте в Firebase Console -> Engage -> '
                    'Messaging -> «Отправить тестовое сообщение», чтобы '
                    'получить push на этом телефоне.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<String?>(
                    future: FirebaseMessaging.instance.getToken(),
                    builder: (context, snapshot) {
                      final token = snapshot.data;

                      if (!snapshot.hasData) {
                        return const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        );
                      }

                      return Row(
                        children: [
                          Expanded(
                            child: Text(
                              token ?? 'Не удалось получить токен',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18),
                            onPressed: token == null
                                ? null
                                : () {
                                    Clipboard.setData(ClipboardData(text: token));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Токен скопирован'),
                                      ),
                                    );
                                  },
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          if (state.providerLabel == 'Email/password' && user?.email != null)
            OutlinedButton.icon(
              onPressed: () => context
                  .read<AuthBloc>()
                  .add(AuthPasswordResetRequested(user!.email!)),
              icon: const Icon(Icons.lock_reset),
              label: const Text('Отправить письмо для смены пароля'),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('logout_button'),
            onPressed: () {
              context.read<AuthBloc>().add(const AuthLogoutRequested());
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
            icon: const Icon(Icons.logout),
            label: const Text('Выйти из аккаунта'),
          ),
        ],
      ),
    );
  }
}
