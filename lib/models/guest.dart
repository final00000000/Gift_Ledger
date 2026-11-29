import 'dart:convert';
import 'ledger/model_values.dart';

class Guest {
  final String? stableId;
  final List<String> aliases;

  final int? id;
  final String name;
  final String relationship;
  final String? phone;
  final String? note;

  Guest({
    this.stableId,
    this.aliases = const [],
    this.id,
    required this.name,
    required this.relationship,
    this.phone,
    this.note,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'stableId': stableId,
      'aliases': jsonEncode(aliases),
      'name': name,
      'relationship': relationship,
      'phone': phone,
      'note': note,
    };
  }

  factory Guest.fromMap(Map<String, dynamic> map) {
    return Guest(
      id: map['id'] as int?,
      stableId: map['stableId'] as String?,
      aliases: decodeStringList(map['aliases']),
      name: map['name'] as String,
      relationship: map['relationship'] as String,
      phone: map['phone'] as String?,
      note: map['note'] as String?,
    );
  }

  Guest copyWith({
    Object? stableId = absentValue,
    List<String>? aliases,
    Object? id = absentValue,
    String? name,
    String? relationship,
    Object? phone = absentValue,
    Object? note = absentValue,
  }) {
    return Guest(
      stableId: identical(stableId, absentValue)
          ? this.stableId
          : stableId as String?,
      aliases: aliases ?? this.aliases,
      id: identical(id, absentValue) ? this.id : id as int?,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      phone: identical(phone, absentValue) ? this.phone : phone as String?,
      note: identical(note, absentValue) ? this.note : note as String?,
    );
  }
}

// 关系类型常量
class RelationshipTypes {
  static const String family = '家人';
  static const String relative = '亲戚';
  static const String friend = '朋友';
  static const String colleague = '同事';
  static const String classmate = '同学';
  static const String neighbor = '邻居';
  static const String other = '其他';

  static List<String> get all => [
        family,
        relative,
        friend,
        colleague,
        classmate,
        neighbor,
        other,
      ];
}
