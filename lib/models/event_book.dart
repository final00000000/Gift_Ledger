import 'ledger/model_values.dart';

class EventBook {
  final String? stableId;
  final bool isClosed;
  final DateTime? closedAt;

  final int? id;
  final String name;
  final String type;
  final DateTime date;
  final String? lunarDate;
  final String? note;
  final DateTime createdAt;

  EventBook({
    this.stableId,
    this.isClosed = false,
    this.closedAt,
    this.id,
    required this.name,
    required this.type,
    required this.date,
    this.lunarDate,
    this.note,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'stableId': stableId,
      'isClosed': isClosed ? 1 : 0,
      'closedAt': closedAt?.toIso8601String(),
      'name': name,
      'type': type,
      'date': date.toIso8601String(),
      'lunarDate': lunarDate,
      'note': note,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory EventBook.fromMap(Map<String, dynamic> map) {
    return EventBook(
      id: map['id'] as int?,
      stableId: map['stableId'] as String?,
      isClosed: map['isClosed'] == 1 || map['isClosed'] == true,
      closedAt: map['closedAt'] == null
          ? null
          : DateTime.parse(map['closedAt'] as String),
      name: map['name'] as String,
      type: map['type'] as String,
      date: DateTime.parse(map['date'] as String),
      lunarDate: map['lunarDate'] as String?,
      note: map['note'] as String?,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }

  EventBook copyWith({
    Object? stableId = absentValue,
    bool? isClosed,
    Object? closedAt = absentValue,
    Object? id = absentValue,
    String? name,
    String? type,
    DateTime? date,
    Object? lunarDate = absentValue,
    Object? note = absentValue,
    DateTime? createdAt,
  }) {
    return EventBook(
      stableId: identical(stableId, absentValue)
          ? this.stableId
          : stableId as String?,
      isClosed: isClosed ?? this.isClosed,
      closedAt: identical(closedAt, absentValue)
          ? this.closedAt
          : closedAt as DateTime?,
      id: identical(id, absentValue) ? this.id : id as int?,
      name: name ?? this.name,
      type: type ?? this.type,
      date: date ?? this.date,
      lunarDate: identical(lunarDate, absentValue)
          ? this.lunarDate
          : lunarDate as String?,
      note: identical(note, absentValue) ? this.note : note as String?,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
