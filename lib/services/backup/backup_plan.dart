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
    this.sourceFormatVersion,
    this.legacyIdentityCount = 0,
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

  /// 原始备份声明的格式版本，与应用版本无关。
  final String? sourceFormatVersion;

  /// 旧备份中缺少稳定身份、恢复时将自动补齐的对象数量。
  final int legacyIdentityCount;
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
        sourceFormatVersion: sourceFormatVersion,
        legacyIdentityCount: legacyIdentityCount,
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
