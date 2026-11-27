import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import 'package:flutter_application_4/bloc/auth_bloc.dart';
import 'package:flutter_application_4/screens/register_screen.dart';

import '../mocks.mocks.dart';

void main() {
  late MockFirebaseAuth firebaseAuth;
  late AuthBloc authBloc;

  setUp(() {
    firebaseAuth = MockFirebaseAuth();
    authBloc = AuthBloc(
      firebaseAuth: firebaseAuth,
      googleSignIn: MockGoogleSignIn(),
      repository: MockFirestoreTaskRepository(),
      presenceService: MockPresenceService(),
      analyticsService: MockAnalyticsService(),
    );
  });

  tearDown(() => authBloc.close());

  testWidgets(
    'заполнение формы (enterText) и нажатие «Зарегистрироваться» (Tap) '
    'вызывает createUserWithEmailAndPassword',
    (tester) async {
      // MockUserCredential — пустой мок без сгенерированных дефолтов
      // (Mockito не смог сгенерировать dummy-значения для его геттеров),
      // поэтому `user` стабим явно: _onRegisterRequested дергает
      // `credential.user?.updateDisplayName(...)`, а без стаба
      // необстабленный геттер на строгом моке бросает MissingStubError.
      final credential = MockUserCredential();
      when(credential.user).thenReturn(null);

      when(
        firebaseAuth.createUserWithEmailAndPassword(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenAnswer((_) async => credential);

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: authBloc,
            child: const RegisterScreen(),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('register_name_field')),
        'Иван Иванов',
      );
      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'ivan@test.com',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        'qwerty1',
      );
      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pump();

      verify(
        firebaseAuth.createUserWithEmailAndPassword(
          email: 'ivan@test.com',
          password: 'qwerty1',
        ),
      ).called(1);
    },
  );
}
