import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/gift.dart';
import '../../models/ledger/model_values.dart';
import '../../services/ledger/entry_review.dart';
import '../../services/security_service.dart';
import '../../utils/money_format.dart';
import '../privacy/privacy_guard.dart';
import 'ledger_design.dart';
import 'ledger_primitives.dart';

Future<List<GiftEntry>?> showEntryReview(
    BuildContext context, EntryReview review,
    {Map<String, bool>? decisions}) {
  FocusManager.instance.primaryFocus?.unfocus();
  // 弹层会随主题重建，共享同一份核对决定，避免清空已完成的选择。
  final retainedDecisions = decisions ?? <String, bool>{};
  return showModalBottomSheet<List<GiftEntry>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => PrivacyGuard(
        child: EntryReviewSheet(review: review, decisions: retainedDecisions)),
  );
}

class EntryPaymentSummary extends StatelessWidget {
  const EntryPaymentSummary({super.key, required this.gifts});
  final List<Gift> gifts;

  @override
  Widget build(BuildContext context) {
    final totals = <(bool, String), (int, int)>{};
    for (final gift in gifts) {
      final key = (gift.isReceived, gift.paymentMethod);
      final previous = totals[key] ?? (0, 0);
      totals[key] =
          (previous.$1 + 1, previous.$2 + (gift.amount * 100).round());
    }
    final received = totals.entries
        .where((item) => item.key.$1)
        .fold<int>(0, (sum, item) => sum + item.value.$2);
    final sent = totals.entries
        .where((item) => !item.key.$1)
        .fold<int>(0, (sum, item) => sum + item.value.$2);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('本次录入 ${gifts.length} 笔',
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: LedgerColors.of(context).ink)),
      for (final item in totals.entries)
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 4,
              children: [
                Text(
                    '${item.key.$1 ? '收礼' : '送礼'} · ${PaymentMethods.labels[item.key.$2]} · ${item.value.$1} 笔'),
                Text('¥${formatMoney(item.value.$2 / 100)}',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontFeatures: ledgerTabularFigures)),
              ],
            )),
      if (totals.isNotEmpty) ...[
        const Divider(height: 24),
        Wrap(spacing: 20, runSpacing: 8, children: [
          if (totals.keys.any((key) => key.$1))
            Text('收礼合计 ¥${formatMoney(received / 100)}',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: LedgerColors.of(context).ink)),
          if (totals.keys.any((key) => !key.$1))
            Text('送礼合计 ¥${formatMoney(sent / 100)}',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: LedgerColors.of(context).ink)),
        ]),
      ],
    ]);
  }
}

class EntryReviewSheet extends StatefulWidget {
  const EntryReviewSheet(
      {super.key, required this.review, required this.decisions});
  final EntryReview review;
  final Map<String, bool> decisions;
  @override
  State<EntryReviewSheet> createState() => _EntryReviewSheetState();
}

class _EntryReviewSheetState extends State<EntryReviewSheet> {
  late final _all = widget.review.duplicates({});
  late final _keys = {
    for (final index in _all.keys)
      index: jsonEncode([
        widget.review.entries[index].lineNumber,
        widget.review.entries[index].guest.toMap(),
        widget.review.entries[index].gift.toMap(),
        widget
            .review.guard.books[widget.review.entries[index].gift.eventBookId],
        for (final match in _all[index]!)
          [match.lineNumber, match.gift.toMap()],
      ])
  };

  @override
  Widget build(BuildContext context) {
    final excluded = {
      for (final i in _all.keys)
        if (widget.decisions[_keys[i]] == false) i
    };
    final activeMatches = widget.review.duplicates(excluded);
    final pending = activeMatches.keys
        .where((i) => widget.decisions[_keys[i]] == null)
        .length;
    final accepted = [
      for (var i = 0; i < widget.review.entries.length; i++)
        if (!excluded.contains(i)) widget.review.entries[i]
    ];
    final rows = _all.keys.toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.86,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const LedgerSheetHandle(),
        Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 12),
            child: Row(children: [
              Expanded(
                  child: Text('核对本次录入',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.of(context).ink))),
              IconButton(
                  tooltip: '返回修改',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded)),
            ])),
        Expanded(
            child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: rows.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: LedgerSurface(
                      child: EntryPaymentSummary(
                          gifts: accepted.map((e) => e.gift).toList())));
            }
            final i = rows[index - 1];
            final entry = widget.review.entries[i];
            final choice = widget.decisions[_keys[i]];
            final matches = activeMatches[i] ?? _all[i]!;
            return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: LedgerSurface(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('第 ${entry.lineNumber} 行 · ${entry.guest.name}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                                color: LedgerColors.of(context).ink)),
                        const SizedBox(height: 6),
                        Text(_describe(entry.gift)),
                        const Divider(height: 24),
                        Text(
                            choice == false
                                ? '已跳过这笔'
                                : activeMatches[i] == null
                                    ? '相关行已跳过，本行可以录入'
                                    : '请核对以下相同金额的往来',
                            style: TextStyle(
                                color: LedgerColors.of(context).muted)),
                        for (final match in matches)
                          Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                  '${match.lineNumber == null ? '已入账' : '本批第 ${match.lineNumber} 行'} · ${_describe(match.gift)}')),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          TextButton.icon(
                              onPressed: () => setState(
                                  () => widget.decisions[_keys[i]!] = false),
                              icon: Icon(
                                  choice == false
                                      ? Icons.check_circle_rounded
                                      : Icons.remove_circle_outline,
                                  size: 18),
                              label: const Text('跳过这笔')),
                          OutlinedButton.icon(
                              onPressed: () => setState(
                                  () => widget.decisions[_keys[i]!] = true),
                              icon: Icon(
                                  choice == true
                                      ? Icons.check_circle_rounded
                                      : Icons.add_circle_outline,
                                  size: 18),
                              label: const Text('确实是另一笔')),
                        ]),
                      ]),
                ));
          },
        )),
        LedgerBottomBar(
          caption: pending > 0
              ? Text('还有 $pending 行需核对')
              : Text('已跳过 ${excluded.length} 行'),
          child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: pending > 0
                    ? null
                    : () {
                        if (SecurityService().isUnlocked.value) {
                          Navigator.pop(context, accepted);
                        }
                      },
                style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 50), shape: ledgerButtonShape),
                child: Text('确认录入 ${accepted.length} 笔'),
              )),
        ),
      ]),
    );
  }

  String _describe(Gift gift) =>
      '${DateFormat('yyyy-MM-dd').format(gift.date)} · ${gift.isReceived ? '收礼' : '送礼'} '
      '¥${formatMoney(gift.amount)} · ${PaymentMethods.labels[gift.paymentMethod]}';
}
