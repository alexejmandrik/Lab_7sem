import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import 'package:flutter_application_4/bloc/auth_bloc.dart';
import 'package:flutter_application_4/bloc/auth_event.dart';
import 'package:flutter_application_4/bloc/auth_state.dart';

import '../mocks.mocks.dart';

void main() {
  late MockFirebaseAuth firebaseAuth;
  late MockGoogleSignIn googleSignIn;
  late MockFirestoreTaskRepository repository;
  late MockPresenceService presenceService;
  late MockAnalyticsService analytics;

  setUp(() {
    firebaseAuth = MockFirebaseAuth();
    googleSignIn = MockGoogleSignIn();
    repository = MockFirestoreTaskRepository();
    presenceService = MockPresenceService();
    analytics = MockAnalyticsService();
  });

  AuthBloc buildBloc() => AuthBloc(
        firebaseAuth: firebaseAuth,
        googleSignIn: googleSignIn,
        repository: repository,
        presenceService: presenceService,
        analyticsService: analytics,
      );

  group('AuthBloc', () {
    test(
      'успешный вход вызывает signInWithEmailAndPassword и analytics.logLogin',
      () async {
        when(
          firebaseAuth.signInWithEmailAndPassword(
            email: anyNamed('email'),
            password: anyNamed('password'),
          ),
        ).thenAnswer((_) async => MockUserCredential());
        when(analytics.logLogin(any)).thenAnswer((_) async {});

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(
          const AuthLoginRequested(email: 'a@a.com', password: '123456'),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, AuthStatus.authenticating);
        verify(
          firebaseAuth.signInWithEmailAndPassword(
            email: 'a@a.com',
            password: '123456',
          ),
        ).called(1);
        verify(analytics.logLogin('password')).called(1);
      },
    );

    test(
      'неверный пароль возвращает понятное пользователю сообщение об ошибке',
      () async {
        when(
          firebaseAuth.signInWithEmailAndPassword(
            email: anyNamed('email'),
            password: anyNamed('password'),
          ),
        ).thenThrow(FirebaseAuthException(code: 'wrong-password'));

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(
          const AuthLoginRequested(email: 'a@a.com', password: 'wrong'),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, AuthStatus.unauthenticated);
        expect(bloc.state.errorMessage, 'Неверный email или пароль.');
      },
    );
  });
}
