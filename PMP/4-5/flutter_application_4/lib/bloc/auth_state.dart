import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

enum AuthStatus { unknown, authenticating, authenticated, unauthenticated }

class AuthState extends Equatable {
  final AuthStatus status;
  final User? firebaseUser;
  final AppUser? profile;
  final String? errorMessage;
  final String? infoMessage;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.firebaseUser,
    this.profile,
    this.errorMessage,
    this.infoMessage,
  });

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && firebaseUser != null;

  String get providerLabel {
    final providers = firebaseUser?.providerData ?? const [];
    if (providers.any((p) => p.providerId == 'google.com')) return 'Google';
    if (providers.any((p) => p.providerId == 'password')) {
      return 'Email/password';
    }
    return providers.isNotEmpty ? providers.first.providerId : '—';
  }

  AuthState copyWith({
    AuthStatus? status,
    User? firebaseUser,
    bool clearFirebaseUser = false,
    AppUser? profile,
    bool clearProfile = false,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      firebaseUser:
          clearFirebaseUser ? null : (firebaseUser ?? this.firebaseUser),
      profile: clearProfile ? null : (profile ?? this.profile),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        firebaseUser?.uid,
        profile,
        errorMessage,
        infoMessage,
      ];
}
