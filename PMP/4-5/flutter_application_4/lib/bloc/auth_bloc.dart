import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/analytics_service.dart';
import '../services/firestore_task_repository.dart';
import '../services/presence_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// BLoC аутентификации: email/password (Firebase Auth), дополнительный
/// провайдер Google Sign-In, сброс пароля по email, профиль пользователя
/// в Firestore и присутствие (online/offline) в Realtime Database.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    FirestoreTaskRepository? repository,
    PresenceService? presenceService,
    AnalyticsService? analyticsService,
  })  : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn(),
        _repository = repository ?? FirestoreTaskRepository(),
        _presenceService = presenceService ?? PresenceService(),
        _analytics = analyticsService ?? AnalyticsService(),
        super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthUserChanged>(_onUserChanged);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthGoogleSignInRequested>(_onGoogleSignInRequested);
    on<AuthPasswordResetRequested>(_onPasswordResetRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  final FirestoreTaskRepository _repository;
  final PresenceService _presenceService;
  final AnalyticsService _analytics;

  StreamSubscription<User?>? _authStateSub;

  // Имя, введённое на экране регистрации, временно сохраняется здесь
  // и используется в _onUserChanged() ВМЕСТО user.displayName.
  //
  // Причина: authStateChanges() обычно успевает прислать событие о
  // новом пользователе РАНЬШЕ, чем в _onRegisterRequested() завершится
  // отдельный await credential.user?.updateDisplayName(event.name) —
  // это гонка между двумя независимыми асинхронными цепочками.
  // ensureProfile() создаёт документ в Firestore только один раз
  // (если он уже есть — возвращает как есть), поэтому если в момент
  // первого вызова user.displayName ещё null, профиль навсегда
  // останется с именем = email вместо введённого пользователем имени.
  String? _pendingDisplayName;

  void _onStarted(AuthStarted event, Emitter<AuthState> emit) {
    emit(state.copyWith(status: AuthStatus.authenticating));

    // Мост между Stream Firebase Auth и событиями BLoC — тот же приём,
    // что и подписка на Hive ValueListenable в TaskBloc лабораторной №10.
    //
    // Подписку обязательно сохраняем и отменяем в close(): без этого,
    // например, в integration-тестах (где app.main() и, соответственно,
    // новый AuthBloc создаются заново для каждого testWidgets) после
    // закрытия bloc'а предыдущего теста реальный поток Firebase Auth
    // всё ещё может прислать событие и попытаться сделать add() на уже
    // закрытом bloc'е — StateError: "Cannot add new events after
    // calling close".
    _authStateSub = _auth.authStateChanges().listen(
      (user) => add(AuthUserChanged(user)),
    );
  }

  @override
  Future<void> close() {
    _authStateSub?.cancel();
    return super.close();
  }

  Future<void> _onUserChanged(
    AuthUserChanged event,
    Emitter<AuthState> emit,
  ) async {
    final user = event.user;

    if (user == null) {
      // Останавливаем отслеживание присутствия здесь, а не только в
      // _onLogoutRequested: этот путь срабатывает при ЛЮБОЙ причине
      // user == null (кнопка выхода, сторонний signOut(), протухший
      // токен), так что подписка на .info/connected гарантированно не
      // переживёт сессию, под которую она была создана.
      _presenceService.stopTracking();

      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          clearFirebaseUser: true,
          clearProfile: true,
        ),
      );
      return;
    }

    emit(state.copyWith(status: AuthStatus.authenticating, firebaseUser: user));

    try {
      final profile = await _repository.ensureProfile(
        uid: user.uid,
        email: user.email,
        displayName: _pendingDisplayName ?? user.displayName,
      );
      _pendingDisplayName = null;

      _presenceService.goOnline(user.uid);

      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          firebaseUser: user,
          profile: profile,
          clearError: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Не удалось загрузить профиль: $e',
        ),
      );
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.authenticating, clearError: true));

    // Сохраняем имя ДО вызова createUserWithEmailAndPassword: как
    // только аккаунт создан, authStateChanges() может прислать
    // событие ещё до того, как ниже завершится updateDisplayName().
    _pendingDisplayName = event.name;

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: event.email,
        password: event.password,
      );

      await credential.user?.updateDisplayName(event.name);
      await _analytics.logSignUp('password');
      // Дальнейший переход в authenticated произойдёт через
      // authStateChanges -> _onUserChanged.
    } on FirebaseAuthException catch (e) {
      _pendingDisplayName = null;
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: _mapAuthError(e),
        ),
      );
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.authenticating, clearError: true));

    try {
      await _auth.signInWithEmailAndPassword(
        email: event.email,
        password: event.password,
      );
      await _analytics.logLogin('password');
    } on FirebaseAuthException catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: _mapAuthError(e),
        ),
      );
    }
  }

  Future<void> _onGoogleSignInRequested(
    AuthGoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.authenticating, clearError: true));

    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        // Пользователь отменил выбор аккаунта.
        emit(state.copyWith(status: AuthStatus.unauthenticated));
        return;
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;

      await (isNewUser
          ? _analytics.logSignUp('google.com')
          : _analytics.logLogin('google.com'));
    } on FirebaseAuthException catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: _mapAuthError(e),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Не удалось войти через Google: $e',
        ),
      );
    }
  }

  Future<void> _onPasswordResetRequested(
    AuthPasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _auth.sendPasswordResetEmail(email: event.email);
      emit(
        state.copyWith(
          infoMessage: 'Письмо для сброса пароля отправлено на ${event.email}',
          clearError: true,
        ),
      );
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(errorMessage: _mapAuthError(e)));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final uid = state.firebaseUser?.uid;

    // Останавливаем отслеживание присутствия ДО явного ухода в offline
    // и до signOut(): иначе подписка может поймать ещё одно событие
    // реконнекта уже после смены токена аутентификации.
    _presenceService.stopTracking();

    if (uid != null) {
      await _presenceService.goOffline(uid);
    }

    await _analytics.logLogout();
    await _googleSignIn.signOut();
    await _auth.signOut();
    // Дальше authStateChanges пришлёт user == null -> _onUserChanged.
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Некорректный email.';
      case 'user-disabled':
        return 'Учётная запись отключена.';
      case 'user-not-found':
        return 'Пользователь с таким email не найден.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Неверный email или пароль.';
      case 'email-already-in-use':
        return 'Этот email уже зарегистрирован.';
      case 'weak-password':
        return 'Пароль слишком простой (минимум 6 символов).';
      default:
        return e.message ?? 'Ошибка аутентификации (${e.code}).';
    }
  }
}
