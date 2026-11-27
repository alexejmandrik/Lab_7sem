import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth_bloc.dart';
import '../bloc/task_bloc.dart';
import '../bloc/task_event.dart';
import '../bloc/task_state.dart';
import '../models/task_model.dart';
import '../services/firestore_task_repository.dart';
import '../services/remote_config_service.dart';
import '../widgets/task_card_widget.dart';
import 'task_form_screen.dart';
import 'favorites_screen.dart';
import 'profile_screen.dart';
import 'hive_demo_screen.dart';
import 'task_list_screen.dart';

class HiveTasksScreen extends StatelessWidget {
  const HiveTasksScreen({super.key});

  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _edit(BuildContext context, Task task) {
    final canManage = context.read<TaskBloc>().state.canManage;

    if (!canManage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('У вас нет прав на редактирование задач'),
        ),
      );
      return;
    }

    _open(context, TaskFormScreen(task: task));
  }

  void _delete(BuildContext context, String taskId) {
    // Отправка события без ожидания результата и без перерисовки —
    // результат (успех/ошибка) обрабатывается в BlocListener ниже.
    context.read<TaskBloc>().add(TaskDeleted(taskId));
  }

  /// Создаёт несколько демонстрационных задач от имени текущего
  /// пользователя — удобно, чтобы не заполнять список вручную перед
  /// показом лабораторной работы. Пишет напрямую через репозиторий
  /// (а не через TaskBloc/TaskSaved), чтобы не заспамить экран пятью
  /// одинаковыми снекбарами «Задача сохранена».
  Future<void> _seedSampleTasks(BuildContext context) async {
    final uid = context.read<AuthBloc>().state.firebaseUser?.uid;
    if (uid == null) return;

    final repository = FirestoreTaskRepository();
    final samples = <Task>[
      Task(
        title: 'Дизайн главного экрана',
        date: '12 янв',
        linksCount: 3,
        commentsCount: 5,
        status: 'Complete',
        tags: [
          TaskTag(
            label: 'Design',
            backgroundColor: const Color(0xFFE8D7FF),
            textColor: Colors.purple,
          ),
        ],
      ),
      Task(
        title: 'Интеграция Firebase Auth',
        date: '15 янв',
        linksCount: 1,
        commentsCount: 2,
        status: 'To Do',
        tags: [
          TaskTag(
            label: 'Backend',
            backgroundColor: const Color(0xFFD7E9FF),
            textColor: Colors.blue,
          ),
        ],
      ),
      Task(
        title: 'Написать Security Rules',
        date: '18 янв',
        linksCount: 0,
        commentsCount: 1,
        status: 'In Review',
        tags: [
          TaskTag(
            label: 'Security',
            backgroundColor: const Color(0xFFFFE8D1),
            textColor: Colors.orange,
          ),
        ],
      ),
      Task(
        title: 'Тестирование push-уведомлений',
        date: '20 янв',
        linksCount: 2,
        commentsCount: 0,
        status: 'To Do',
        tags: [
          TaskTag(
            label: 'QA',
            backgroundColor: const Color(0xFFD7FFE0),
            textColor: Colors.green,
          ),
        ],
      ),
      Task(
        title: 'Презентация лабораторной',
        date: '25 янв',
        linksCount: 0,
        commentsCount: 3,
        status: 'Complete',
        tags: [
          TaskTag(
            label: 'Docs',
            backgroundColor: const Color(0xFFFFD7EB),
            textColor: Colors.pink,
          ),
        ],
      ),
    ];

    for (final task in samples) {
      await repository.createTask(task.copyWith(ownerId: uid));
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Добавлено ${samples.length} тестовых задач')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Remote Config (п.11): цвет кнопки добавления задачи можно
    // поменять в консоли Firebase без пересборки приложения — экран
    // переподписан на onConfigUpdated и перерисуется сразу после
    // публикации новых значений параметров.
    return StreamBuilder<void>(
      stream: RemoteConfigService.instance.onConfigUpdated,
      builder: (context, _) => _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return BlocListener<TaskBloc, TaskState>(
      // Реагируем только на завершение действий «удаление задачи» —
      // это side effect (снекбар), а не перерисовка списка.
      listenWhen: (previous, current) =>
          current.actionKind == TaskActionKind.taskDeleted &&
          current.actionStatus != TaskActionStatus.idle &&
          (previous.actionStatus != current.actionStatus ||
              previous.actionMessage != current.actionMessage),
      listener: (context, state) {
        if (state.actionStatus == TaskActionStatus.success ||
            state.actionStatus == TaskActionStatus.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionMessage ?? '')),
          );
        }
      },
      child: BlocBuilder<TaskBloc, TaskState>(
        builder: (context, state) {
          final user = state.currentUser;
          final canManage = state.canManage;
          final tasks = state.allTasks;

          return Scaffold(
            appBar: AppBar(
              // Remote Config (п.11): цвет шапки экрана можно поменять в
              // консоли Firebase без пересборки приложения — весь AppBar
              // переподписан (см. StreamBuilder в build()) и перерисуется
              // сразу после Publish changes.
              backgroundColor: RemoteConfigService.instance.accentColor,
              foregroundColor: Colors.black87,
              title: const Text('Задачи'),
              actions: [
                IconButton(
                  key: const Key('profile_button'),
                  tooltip: 'Профиль',
                  onPressed: () => _open(context, const ProfileScreen()),
                  icon: const Icon(Icons.person),
                ),
                IconButton(
                  key: const Key('favorites_button'),
                  tooltip: 'Избранное',
                  onPressed: () => _open(context, const FavoritesScreen()),
                  icon: const Icon(Icons.favorite),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'demo') {
                      _open(context, const HiveDemoScreen());
                    } else if (value == 'old') {
                      _open(context, const TaskListScreen());
                    } else if (value == 'seed') {
                      _seedSampleTasks(context);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'seed',
                      child: Text('Добавить тестовые задачи'),
                    ),
                    PopupMenuItem(
                      value: 'demo',
                      child: Text('Шифрование и сжатие'),
                    ),
                    PopupMenuItem(
                      value: 'old',
                      child: Text('Интерфейс лабораторной № 6'),
                    ),
                  ],
                ),
              ],
            ),
            floatingActionButton: canManage
                ? FloatingActionButton(
                    key: const Key('add_task_fab'),
                    onPressed: () => _open(context, const TaskFormScreen()),
                    child: const Icon(Icons.add, color: Colors.purple),
                  )
                : null,
            body: Column(
              children: [
                // Демонстрация офлайн-режима и последующей синхронизации
                // (лабораторная №11-12, п.3): Firestore отдаёт данные из
                // локального кэша, пока нет сети, и это видно по метаданным
                // снимка (isFromCache). Как только соединение
                // восстанавливается, баннер исчезает — данные подтверждены
                // сервером.
                if (state.isFromCache)
                  Container(
                    width: double.infinity,
                    color: Colors.orange.shade100,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.cloud_off, size: 18, color: Colors.orange),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Нет связи с сервером — показаны данные из '
                            'локального кэша Firestore. Изменения будут '
                            'синхронизированы автоматически при восстановлении сети.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.account_circle),
                  ),
                  title: Text(user?.name ?? 'Пользователь не определён'),
                  subtitle: Text(user?.roleName ?? ''),
                  trailing: const Icon(Icons.storage),
                ),
                const Divider(height: 1),
                if (state.status == TaskStatus.loading && tasks.isEmpty)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.status == TaskStatus.failure)
                  Expanded(
                    child: Center(
                      child: Text(state.errorMessage ?? 'Ошибка загрузки'),
                    ),
                  )
                else
                  Expanded(
                    child: tasks.isEmpty
                        ? const Center(child: Text('Задач пока нет'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: tasks.length,
                            itemBuilder: (context, index) {
                              final task = tasks[index];
                              final taskId = task.id!;
                              final isFavorite = state.isFavorite(taskId);

                              return Column(
                                children: [
                                  TaskCardWidget(
                                    task: task,
                                    onTap: () => _edit(context, task),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      // Remote Config (п.10): кнопку «лайк»
                                      // можно отключить удалённо без
                                      // пересборки приложения.
                                      if (RemoteConfigService
                                          .instance.isLikeButtonEnabled)
                                        IconButton(
                                          key: ValueKey('favorite_toggle_\$taskId'),
                                          tooltip: isFavorite
                                              ? 'Убрать из избранного'
                                              : 'В избранное',
                                          onPressed: () => context
                                              .read<TaskBloc>()
                                              .add(TaskFavoriteToggled(taskId)),
                                          icon: Icon(
                                            isFavorite
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            color: Colors.pink,
                                          ),
                                        ),
                                      if (canManage)
                                        IconButton(
                                          tooltip: 'Редактировать',
                                          onPressed: () =>
                                              _edit(context, task),
                                          icon: const Icon(Icons.edit),
                                        ),
                                      if (canManage)
                                        IconButton(
                                          tooltip: 'Удалить',
                                          onPressed: () =>
                                              _delete(context, taskId),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                              );
                            },
                          ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
