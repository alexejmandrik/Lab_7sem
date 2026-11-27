import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import 'package:flutter_application_4/bloc/auth_bloc.dart';
import 'package:flutter_application_4/screens/login_screen.dart';

import '../mocks.mocks.dart';

void main() {
  late MockFirebaseAuth firebaseAuth;
  late MockGoogleSignIn googleSignIn;
  late MockFirestoreTaskRepository repository;
  late MockPresenceService presenceService;
  late MockAnalyticsService analytics;
  late AuthBloc authBloc;

  setUp(() {
    firebaseAuth = MockFirebaseAuth();
    googleSignIn = MockGoogleSignIn();
    repository = MockFirestoreTaskRepository();
    presenceService = MockPresenceService();
    analytics = MockAnalyticsService();
    authBloc = AuthBloc(
      firebaseAuth: firebaseAuth,
      googleSignIn: googleSignIn,
      repository: repository,
      presenceService: presenceService,
      analyticsService: analytics,
    );
  });

  tearDown(() => authBloc.close());

  Future<void> pump(WidgetTester tester) {
    return tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: const LoginScreen(),
        ),
      ),
    );
  }

  testWidgets(
    'ввод email/пароля (enterText) и нажатие «Войти» (Tap) вызывает '
    'signInWithEmailAndPassword с введёнными данными',
    (tester) async {
      when(
        firebaseAuth.signInWithEmailAndPassword(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenAnswer((_) async => MockUserCredential());

      await pump(tester);

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'user@test.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'qwerty1',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pump();

      verify(
        firebaseAuth.signInWithEmailAndPassword(
          email: 'user@test.com',
          password: 'qwerty1',
        ),
      ).called(1);
    },
  );
}
