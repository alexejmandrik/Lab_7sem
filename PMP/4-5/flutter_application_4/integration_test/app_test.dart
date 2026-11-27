import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_application_4/main.dart' as app;
import 'package:flutter_application_4/screens/favorites_screen.dart';
import 'package:flutter_application_4/screens/login_screen.dart';
import 'package:flutter_application_4/screens/profile_screen.dart';

const kAdminEmail = 'lab13.admin.test@example.com';
const kAdminPassword = 'TestPassword123!';
const kDefaultPassword = 'TestPassword123!';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 30),
    Duration step = const Duration(milliseconds: 300),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(step);
    }
    await tester.pump(step);
    if (finder.evaluate().isEmpty) {
      final visibleTexts = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .where((t) => t != null && t.trim().isNotEmpty)
          .toList();
      fail(
        'pumpUntilFound: виджет не найден за $timeout (finder: $finder).\n'
        'Видимый на экране текст в этот момент: $visibleTexts',
      );
    }
  }

  Future<void> launchApp(WidgetTester tester) async {
    app.main();
    await tester.pump(const Duration(seconds: 2));

    await pumpUntilFound(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget.key == const Key('login_submit_button') ||
            widget.key == const Key('profile_button'),
      ),
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> ensureLoggedOut(WidgetTester tester) async {
    if (find.byType(LoginScreen).evaluate().isNotEmpty) return;

    await fb_auth.FirebaseAuth.instance.signOut();
    await pumpUntilFound(tester, find.byType(LoginScreen));

    expect(find.byType(LoginScreen), findsOneWidget);
  }

  Future<void> login(
    WidgetTester tester,
    String email,
    String password,
  ) async {
    await tester.enterText(find.byKey(const Key('login_email_field')), email);
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      password,
    );

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('profile_button')),
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> registerNewUser(
    WidgetTester tester, {
    required String name,
    required String email,
    required String password,
  }) async {
    await tester.tap(find.text('Нет аккаунта? Зарегистрироваться'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('register_name_field')), name);
    await tester.enterText(
      find.byKey(const Key('register_email_field')),
      email,
    );
    await tester.enterText(
      find.byKey(const Key('register_password_field')),
      password,
    );

    // Скрываем системную клавиатуру перед тапом по кнопке отправки —
    // иначе форма ещё "сжата" под открытую клавиатуру, и физический
    // тап промахивается мимо кнопки (см. комментарий в ensureLoggedOut
    // про ту же природу проблемы с logout_button).
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('register_submit_button')));
    await pumpUntilFound(
      tester,
      find.byKey(const Key('profile_button')),
      timeout: const Duration(seconds: 30),
    );
  }

  testWidgets('Администратор: добавление новой задачи', (tester) async {
    await launchApp(tester);
    await ensureLoggedOut(tester);

    await login(tester, kAdminEmail, kAdminPassword);

    expect(
      find.byKey(const Key('add_task_fab')),
      findsOneWidget,
      reason:
          'Аккаунту $kAdminEmail нужно один раз вручную выставить '
          'role=admin в Firestore -> users/{uid} (см. комментарий в '
          'начале файла)',
    );

    final taskTitle =
        'Интеграционный тест ${DateTime.now().millisecondsSinceEpoch}';

    await tester.tap(find.byKey(const Key('add_task_fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('task_form_title_field')),
      taskTitle,
    );
    await tester.enterText(
      find.byKey(const Key('task_form_date_field')),
      '01 янв',
    );
    await tester.enterText(find.byKey(const Key('task_form_links_field')), '0');
    await tester.enterText(
      find.byKey(const Key('task_form_comments_field')),
      '0',
    );

    await tester.tap(find.byKey(const Key('task_form_save_button')));
    await pumpUntilFound(tester, find.text(taskTitle));

    expect(find.text(taskTitle), findsOneWidget);
  });

  testWidgets('Пользователь: добавление и удаление задачи из избранного', (
    tester,
  ) async {
    await launchApp(tester);
    await ensureLoggedOut(tester);

    final email =
        'lab13.user.${DateTime.now().millisecondsSinceEpoch}@example.com';
    await registerNewUser(
      tester,
      name: 'Интеграционный тест',
      email: email,
      password: kDefaultPassword,
    );

    expect(find.byKey(const Key('add_task_fab')), findsNothing);

    final favoriteIconFinder = find.byTooltip('В избранное');
    await pumpUntilFound(tester, favoriteIconFinder);
    final favoriteButton = favoriteIconFinder.first;

    await tester.tap(favoriteButton);
    await pumpUntilFound(tester, find.byTooltip('Убрать из избранного'));

    await tester.tap(find.byKey(const Key('favorites_button')));
    await pumpUntilFound(tester, find.byType(FavoritesScreen));

    expect(find.byType(FavoritesScreen), findsOneWidget);
    await pumpUntilFound(
      tester,
      find.widgetWithText(TextButton, 'Убрать из избранного'),
    );
    expect(
      find.widgetWithText(TextButton, 'Убрать из избранного'),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(TextButton, 'Убрать из избранного').first,
    );
    await pumpUntilFound(
      tester,
      find.text('В избранном пока ничего нет'),
    );

    expect(find.text('В избранном пока ничего нет'), findsOneWidget);
  });

  testWidgets(
    'Профиль: просмотр информации о текущем пользователе',
    (tester) async {
      await launchApp(tester);
      await ensureLoggedOut(tester);

      final email =
          'lab13.profile.${DateTime.now().millisecondsSinceEpoch}@example.com';
      await registerNewUser(
        tester,
        name: 'Профиль Тестовый',
        email: email,
        password: kDefaultPassword,
      );

      await tester.tap(find.byKey(const Key('profile_button')));
      await pumpUntilFound(tester, find.byType(ProfileScreen));

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Профиль Тестовый'), findsOneWidget);
      expect(find.text(email), findsOneWidget);
      expect(find.text('Пользователь'), findsWidgets); // роль по умолчанию
    },
  );
}
