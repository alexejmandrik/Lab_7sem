
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

part 'task_model.g.dart';

@HiveType(typeId: 0)
class TaskTag {
  @HiveField(0)
  final String label;

  @HiveField(1)
  final int backgroundColorValue;

  @HiveField(2)
  final int textColorValue;

  Color get backgroundColor => Color(backgroundColorValue);
  Color get textColor => Color(textColorValue);

  TaskTag({
    required this.label,
    Color? backgroundColor,
    Color? textColor,
    int? backgroundColorValue,
    int? textColorValue,
  })  : backgroundColorValue =
            backgroundColorValue ??
            backgroundColor?.toARGB32() ??
            Colors.white.toARGB32(),
        textColorValue =
            textColorValue ??
            textColor?.toARGB32() ??
            Colors.black.toARGB32();

  /// Сериализация тега в формат, пригодный для хранения внутри
  /// документа Firestore (список карт). Не связано с Hive —
  /// используется только новым Firestore-репозиторием задач.
  Map<String, dynamic> toFirestoreMap() => {
        'label': label,
        'backgroundColorValue': backgroundColorValue,
        'textColorValue': textColorValue,
      };

  factory TaskTag.fromFirestoreMap(Map<String, dynamic> map) {
    return TaskTag(
      label: map['label'] as String? ?? '',
      backgroundColorValue: map['backgroundColorValue'] as int?,
      textColorValue: map['textColorValue'] as int?,
    );
  }
}

@HiveType(typeId: 1)
class Task {
  @HiveField(0)
  final String title;

  @HiveField(1)
  final List<TaskTag> tags;

  @HiveField(2)
  final String date;

  @HiveField(3)
  final int linksCount;

  @HiveField(4)
  final int commentsCount;

  @HiveField(5)
  final int backgroundColorValue;

  @HiveField(6)
  final bool isDarkText;

  // --- Поля ниже НЕ размечены @HiveField и не участвуют в Hive-сериализации
  // (сгенерированный task_model.g.dart их не трогает, поэтому
  // build_runner пересобирать не нужно). Они нужны только для нового,
  // Firestore-based хранения задач из лабораторной №11-12.
  /// Идентификатор документа Firestore (null — задача ещё не сохранена).
  final String? id;

  /// uid пользователя Firebase, создавшего задачу.
  final String? ownerId;

  /// Статус/колонка задачи: 'Complete' | 'To Do' | 'In Review'.
  /// Раньше статус «вычислялся» по ключу демо-записи (statusFor),
  /// теперь это обычное поле документа — его можно менять через форму.
  final String status;

  Color get backgroundColor => Color(backgroundColorValue);

  Task({
    required this.title,
    required this.tags,
    required this.date,
    required this.linksCount,
    required this.commentsCount,
    Color backgroundColor = Colors.white,
    this.isDarkText = true,
    this.id,
    this.ownerId,
    this.status = 'To Do',
  }) : backgroundColorValue = backgroundColor.toARGB32();

  Task copyWith({
    String? title,
    List<TaskTag>? tags,
    String? date,
    int? linksCount,
    int? commentsCount,
    Color? backgroundColor,
    bool? isDarkText,
    String? id,
    String? ownerId,
    String? status,
  }) {
    return Task(
      title: title ?? this.title,
      tags: tags ?? this.tags,
      date: date ?? this.date,
      linksCount: linksCount ?? this.linksCount,
      commentsCount: commentsCount ?? this.commentsCount,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      isDarkText: isDarkText ?? this.isDarkText,
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      status: status ?? this.status,
    );
  }

  /// Представление задачи для записи в документ Firestore.
  /// Поле `id` в сам документ не кладём — оно совпадает с id документа.
  Map<String, dynamic> toFirestoreMap() => {
        'title': title,
        'tags': tags.map((t) => t.toFirestoreMap()).toList(),
        'date': date,
        'linksCount': linksCount,
        'commentsCount': commentsCount,
        'backgroundColorValue': backgroundColorValue,
        'isDarkText': isDarkText,
        'ownerId': ownerId,
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  factory Task.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawTags = (data['tags'] as List?) ?? const [];

    return Task(
      title: data['title'] as String? ?? '',
      tags: rawTags
          .map((e) => TaskTag.fromFirestoreMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      date: data['date'] as String? ?? '',
      linksCount: (data['linksCount'] as num?)?.toInt() ?? 0,
      commentsCount: (data['commentsCount'] as num?)?.toInt() ?? 0,
      backgroundColor: Color(
        (data['backgroundColorValue'] as num?)?.toInt() ?? Colors.white.toARGB32(),
      ),
      isDarkText: data['isDarkText'] as bool? ?? true,
      id: doc.id,
      ownerId: data['ownerId'] as String?,
      status: data['status'] as String? ?? 'To Do',
    );
  }
}
