/// 只读恢复预检结果；所有数据修改都留到用户确认之后。
class BackupPlan {
  const BackupPlan({
    required this.expectedDigest,
    required this.currentSnapshot,
    required this.mergedSnapshot,
    required this.attachmentEntries,
    required this.newGuests,
    required this.newBooks,
    required this.newGifts,
    required this.duplicates,
    required this.possibleDuplicates,
    required this.errors,
    this.exportDate,
    this.repairableAttachmentIds = const [],
    this.missingAttachmentIds = const [],
  });

  final String expectedDigest;
  final Map<String, dynamic> currentSnapshot;
  final Map<String, dynamic> mergedSnapshot;
  final Map<String, dynamic> attachmentEntries;
  final int newGuests;
  final int newBooks;
  final int newGifts;
  final int duplicates;
  final int possibleDuplicates;
  final List<String> errors;
  final String? exportDate;
  final List<String> repairableAttachmentIds;
  final List<String> missingAttachmentIds;
  bool get canApply => errors.isEmpty;
  bool get hasChanges =>
      newGuests + newBooks + newGifts > 0 || repairableAttachmentIds.isNotEmpty;

  BackupPlan withAttachmentStatus(
          {required List<String> repairable, required List<String> missing}) =>
      BackupPlan(
        expectedDigest: expectedDigest,
        currentSnapshot: currentSnapshot,
        mergedSnapshot: mergedSnapshot,
        attachmentEntries: attachmentEntries,
        newGuests: newGuests,
        newBooks: newBooks,
        newGifts: newGifts,
        duplicates: duplicates,
        possibleDuplicates: possibleDuplicates,
        errors: errors,
        exportDate: exportDate,
        repairableAttachmentIds: List.unmodifiable(repairable),
        missingAttachmentIds: List.unmodifiable(missing),
      );
}

class BackupApplyResult {
  const BackupApplyResult(this.snapshotLocation, this.plan,
      {this.repairedAttachments = 0});
  final String snapshotLocation;
  final BackupPlan plan;
  final int repairedAttachments;
}
