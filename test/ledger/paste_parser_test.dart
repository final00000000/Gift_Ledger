import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/ledger/paste_preview.dart';
import 'package:gift_ledger/services/ledger/paste_parser.dart';

void main() {
  test('支持空格、Tab、中英文逗号和币种符号，精确转成分', () {
    final preview = parsePasteText('张三 500\n李四\t800.50\n王五，￥ 0.01\n赵六,¥1000');
    expect(preview.error, isNull);
    expect(preview.lines.map((line) => line.record!.amountCents),
        [50000, 80050, 1, 100000]);
  });

  test('空白行不生成记录，但原始行号在CRLF和BOM输入中保留', () {
    final preview = parsePasteText('\uFEFF张三 500\r\n\r\n 李四 0.10 \r王五 1');
    expect(preview.lines.map((line) => line.lineNumber), [1, 3, 4]);
    expect(preview.lines.first.record!.name, '张三');
  });

  for (final amount in [
    '0',
    '-5',
    '1.234',
    'NaN',
    'Infinity',
    '1e6',
    '1,000',
    '100元',
    '+100',
    '.5',
    '500.'
  ]) {
    test('拒绝无效金额 $amount，保留异常原行', () {
      final source = '张三 $amount';
      final result = parsePasteText(source);
      expect(result.lines.single.record, isNull);
      expect(result.lines.single.error, isNotEmpty);
      expect(result.lines.single.source, source);
    });
  }

  test('额外字段、空姓名、超长姓名不会静默猜测', () {
    final preview = parsePasteText('张三 500 600\n,500\n${'张' * 81} 100');
    expect(preview.lines.every((line) => line.error != null), isTrue);
  });

  test('输入与行数上限明确拒绝，不截断后部分录入', () {
    expect(parsePasteText(' ').error, isNotNull);
    expect(parsePasteText('张' * (maxPasteCharacters + 1)).lines, isEmpty);
    expect(
        parsePasteText(List.filled(maxPasteLines + 1, '张三 1').join('\n')).error,
        isNotNull);
    expect(parsePasteText('张三 999999999.01').lines.single.error, isNotNull);
    expect(parsePasteText('张三 999999999').lines.single.record!.amountCents,
        maxPasteAmountCents);
  });

  test('小数合计按整数分，不产生浮点误差', () {
    final selection = _select('甲 0.10\n乙 0.20');
    expect(selection.totalCents, 30);
    expect(formatPasteAmount(selection.totalCents), '0.30');
  });

  test('重复行必须确认或排除，同名不同金额不合并', () {
    const source = '张三 500\n张三 500\n张三 800';
    final pending = _select(source);
    expect(pending.records.length, 3);
    expect(pending.duplicateLines, {2});
    expect(pending.canSubmit, isFalse);
    expect(_select(source, confirmed: {2}).canSubmit, isTrue);
    expect(_select(source, excluded: {2}).totalCents, 130000);
    expect(_select(source, excluded: {1}).pendingDuplicateCount, 0);
  });

  test('异常行阻止提交，主动排除后统计有效金额且所有排除时仍不可提交', () {
    const source = '张三 500\n李四 错误';
    expect(_select(source).canSubmit, isFalse);
    final selected = _select(source, excluded: {2});
    expect(selected.canSubmit, isTrue);
    expect(selected.excludedCount, 1);
    expect(selected.totalCents, 50000);
    expect(_select(source, excluded: {1, 2}).canSubmit, isFalse);
  });

  test('提交类型与渠道不会丢失原始姓名金额和行号', () {
    final record = parsePasteText('张三 500')
        .lines
        .single
        .record!
        .withDefaults(isReceived: false, paymentMethod: 'wechat');
    expect(record.name, '张三');
    expect(record.amountCents, 50000);
    expect(record.lineNumber, 1);
    expect(record.isReceived, isFalse);
    expect(record.paymentMethod, 'wechat');
  });
}

PasteSelection _select(String source,
        {Set<int> excluded = const {}, Set<int> confirmed = const {}}) =>
    PasteSelection(
        lines: parsePasteText(source).lines,
        excludedLines: excluded,
        confirmedDuplicates: confirmed);
