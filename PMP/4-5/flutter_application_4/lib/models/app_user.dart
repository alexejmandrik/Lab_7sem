import 'package:hive/hive.dart';

part 'app_user.g.dart';

@HiveType(typeId: 2)
enum UserRole {
  @HiveField(0)
  admin,

  @HiveField(1)
  manager,

  @HiveField(2)
  user,
}

@HiveType(typeId: 3)
class AppUser {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final UserRole role;

  // Поле ниже НЕ размечено @HiveField — не участвует в Hive-сериализации
  // (используется только профилем пользователя Firebase/Firestore из
  // лабораторной №11-12, build_runner пересобирать не нужно).
  final String? email;

  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    this.email,
  });

  String get roleName {
    switch (role) {
      case UserRole.admin:
        return 'Администратор';
      case UserRole.manager:
        return 'Менеджер';
      case UserRole.user:
        return 'Пользователь';
    }
  }

  bool get canManageTasks =>
      role == UserRole.admin || role == UserRole.manager;

  static UserRole roleFromName(String? name) {
    switch (name) {
      case 'admin':
        return UserRole.admin;
      case 'manager':
        return UserRole.manager;
      default:
        return UserRole.user;
    }
  }

  static String roleToName(UserRole role) => role.name;

  /// Документ профиля пользователя в коллекции Firestore `users/{uid}`.
  Map<String, dynamic> toFirestoreMap() => {
        'name': name,
        'email': email,
        'role': roleToName(role),
      };

  factory AppUser.fromFirestore(String uid, Map<String, dynamic> data) {
    return AppUser(
      id: uid,
      name: data['name'] as String? ?? '',
      email: data['email'] as String?,
      role: roleFromName(data['role'] as String?),
    );
  }

  AppUser copyWith({String? name, UserRole? role, String? email}) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      role: role ?? this.role,
      email: email ?? this.email,
    );
  }
}