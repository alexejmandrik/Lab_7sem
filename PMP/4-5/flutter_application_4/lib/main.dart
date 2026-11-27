import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'bloc/auth_bloc.dart';
import 'bloc/auth_event.dart';
import 'bloc/auth_state.dart';
import 'bloc/task_bloc.dart';
import 'bloc/task_event.dart';
import 'models/app_user.dart';
import 'models/task_model.dart';
import 'screens/hive_tasks_screen.dart';
import 'screens/login_screen.dart';
import 'services/analytics_service.dart';
import 'services/firestore_task_repository.dart';
import 'services/hive_service.dart';
import 'services/messaging_service.dart';
import 'services/remote_config_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    FirestoreTaskRepository.configurePersistence();
    await RemoteConfigService.instance.init();
    await MessagingService().init();

    await Hive.initFlutter();

    // Интеграционные тесты (integration_test/app_test.dart) вызывают
    // app.main() заново для каждого testWidgets в ОДНОМ и том же
    // процессе на устройстве — без проверки isAdapterRegistered второй
    // вызов упал бы с HiveError: "There is already a TypeAdapter for
    // typeId 0". В обычном запуске приложения main() и так вызывается
    // один раз, так что проверка ничего не меняет.
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TaskTagAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(TaskAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(UserRoleAdapter());
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(AppUserAdapter());

    await HiveService.init();

    runApp(
      BlocProvider<AuthBloc>(
        create: (_) => AuthBloc()..add(const AuthStarted()),
        child: const MyApp(),
      ),
    );
  } catch (e, stackTrace) {
    debugPrint('STARTUP ERROR: $e');
    debugPrint('$stackTrace');

    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Ошибка запуска приложения:\n$e',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task App',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [AnalyticsService().navigatorObserver],
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFF6F8FA),
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple),
      ),
      home: const AuthGate(),
      builder: (context, child) {
        return BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            if (state.status == AuthStatus.authenticated &&
                state.firebaseUser != null &&
                state.profile != null) {
              final uid = state.firebaseUser!.uid;

              return BlocProvider<TaskBloc>(
                key: ValueKey(uid),
                create: (_) => TaskBloc(
                  uid: uid,
                  initialProfile: state.profile!,
                )..add(const TasksSubscriptionRequested()),
                child: child!,
              );
            }

            return child!;
          },
        );
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        if (state.status == AuthStatus.authenticated &&
            state.firebaseUser != null &&
            state.profile != null) {
          return const HiveTasksScreen();
        }

        if (state.status == AuthStatus.unauthenticated) {
          return const LoginScreen();
        }

        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}
