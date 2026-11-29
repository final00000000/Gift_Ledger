import '../../models/ledger/paste_preview.dart';

const maxPasteLines = 5000;
const maxPasteCharacters = 500000;
const maxPasteNameLength = 80;
const maxPasteAmountCents = 99999999900;

final _separators = RegExp(r'[ \t,，]+');
final _amountPattern = RegExp(r'^[¥￥]?([0-9]+)(?:\.([0-9]{1,2}))?$');
final _currencySpace = RegExp(r'([¥￥])[ \t]+(?=[0-9])');

/// 纯解析入口，可放到 compute 执行。错误行保留，不自动猜测或静默丢弃。
PastePreview parsePasteText(String source) {
  if (source.length > maxPasteCharacters) {
    return PastePreview(lines: [], error: '名单内容过长，请分批粘贴。');
  }
  final rawLines =
      source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  if (rawLines.length > maxPasteLines) {
    return PastePreview(lines: [], error: '一次最多核对 $maxPasteLines 行，请分批录入。');
  }
  final lines = <PasteLine>[];
  for (var index = 0; index < rawLines.length; index++) {
    final raw = rawLines[index].replaceAll('\uFEFF', '').trim();
    if (raw.isEmpty) continue;
    lines.add(_parseLine(raw, index + 1));
  }
  return PastePreview(
    lines: lines,
    error: lines.isEmpty ? '请先粘贴至少一行姓名和金额。' : null,
  );
}

PasteLine _parseLine(String source, int lineNumber) {
  PasteLine invalid(String message) =>
      PasteLine(lineNumber: lineNumber, source: source, error: message);
  final normalized =
      source.replaceAllMapped(_currencySpace, (match) => match[1]!);
  final parts = normalized.split(_separators);
  if (parts.length != 2 || parts.any((part) => part.isEmpty)) {
    return invalid('每行填写“姓名 金额”，使用空格、Tab 或逗号分隔。');
  }
  final name = parts.first;
  if (name.length > maxPasteNameLength) {
    return invalid('姓名最多 $maxPasteNameLength 个字符，请修改后再录入。');
  }
  if (RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) {
    return invalid('姓名中含有无法识别的控制字符。');
  }
  final match = _amountPattern.firstMatch(parts.last);
  if (match == null) {
    return invalid('金额须为正数，最多两位小数；不要填写千位逗号或科学计数法。');
  }
  // 先限制位数再转换，避免超长数字和 Web 整数精度问题。
  final integerPart = match[1]!.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (integerPart.length > 9) return invalid('单笔金额不能超过 999999999 元。');
  final cents = int.parse(integerPart) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
  if (cents <= 0) return invalid('金额必须大于 0。');
  if (cents > maxPasteAmountCents) return invalid('单笔金额不能超过 999999999 元。');
  return PasteLine(
    lineNumber: lineNumber,
    source: source,
    record: PasteRecord(name: name, amountCents: cents, lineNumber: lineNumber),
  );
}
