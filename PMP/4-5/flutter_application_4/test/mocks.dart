import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mockito/annotations.dart';

import 'package:flutter_application_4/services/analytics_service.dart';
import 'package:flutter_application_4/services/firestore_task_repository.dart';
import 'package:flutter_application_4/services/presence_service.dart';

@GenerateNiceMocks([
  MockSpec<FirebaseAuth>(),
  MockSpec<UserCredential>(),
  MockSpec<User>(),
  MockSpec<GoogleSignIn>(),
  MockSpec<FirestoreTaskRepository>(),
  MockSpec<AnalyticsService>(),
  MockSpec<PresenceService>(),
])
void main() {}
