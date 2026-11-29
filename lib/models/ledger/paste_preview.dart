/// 待录入名单中的一笔记录，金额使用整数分，联系人身份由提交流程确认。
class PasteRecord {
  const PasteRecord({
    required this.name,
    required this.amountCents,
    required this.lineNumber,
    this.isReceived = true,
    this.paymentMethod = 'unknown',
  });

  final String name;
  final int amountCents;
  final int lineNumber;
  final bool isReceived;
  final String paymentMethod;

  PasteRecord withDefaults({
    required bool isReceived,
    required String paymentMethod,
  }) =>
      PasteRecord(
        name: name,
        amountCents: amountCents,
        lineNumber: lineNumber,
        isReceived: isReceived,
        paymentMethod: paymentMethod,
      );
}

class PasteLine {
  const PasteLine({
    required this.lineNumber,
    required this.source,
    this.record,
    this.error,
  });

  final int lineNumber;
  final String source;
  final PasteRecord? record;
  final String? error;
}

class PastePreview {
  PastePreview({required List<PasteLine> lines, this.error})
      : lines = List.unmodifiable(lines);

  final List<PasteLine> lines;
  final String? error;
}

/// 仅在解析或用户调整名单时重算，不随列表滚动和隐私开关重新遍历。
class PasteSelection {
  PasteSelection({
    required List<PasteLine> lines,
    required Set<int> excludedLines,
    required Set<int> confirmedDuplicates,
  }) {
    final activeRecords = <PasteRecord>[];
    final duplicateNumbers = <int>{};
    final seen = <(String, int)>{};
    var invalid = 0;
    var amount = 0;
    var excluded = 0;
    for (final line in lines) {
      if (excludedLines.contains(line.lineNumber)) {
        excluded++;
        continue;
      }
      final record = line.record;
      if (record == null) {
        invalid++;
        continue;
      }
      if (!seen.add((record.name, record.amountCents))) {
        duplicateNumbers.add(line.lineNumber);
      }
      activeRecords.add(record);
      amount += record.amountCents;
    }
    records = List.unmodifiable(activeRecords);
    duplicateLines = Set.unmodifiable(duplicateNumbers);
    invalidCount = invalid;
    excludedCount = excluded;
    totalCents = amount;
    pendingDuplicateCount =
        duplicateNumbers.difference(confirmedDuplicates).length;
  }

  late final List<PasteRecord> records;
  late final Set<int> duplicateLines;
  late final int invalidCount;
  late final int excludedCount;
  late final int totalCents;
  late final int pendingDuplicateCount;

  bool get canSubmit =>
      records.isNotEmpty && invalidCount == 0 && pendingDuplicateCount == 0;
}

String formatPasteAmount(int cents) =>
    '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
