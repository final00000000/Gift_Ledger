import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/event_book.dart';
import '../../models/gift.dart';
import '../../services/security_service.dart';
import '../../utils/money_format.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy/privacy_guard.dart';

class GiftLinkChoice {
  const GiftLinkChoice(this.gift);
  final Gift? gift;
}

Future<GiftLinkChoice?> showGiftLinkPicker(
  BuildContext context, {
  required String name,
  required List<Gift> candidates,
  required Map<int, EventBook?> books,
  int? selectedId,
}) =>
    showModalBottomSheet<GiftLinkChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => PrivacyGuard(
          child: GiftLinkPicker(
              name: name,
              candidates: candidates,
              books: books,
              selectedId: selectedId)),
    );

class GiftLinkPicker extends StatefulWidget {
  const GiftLinkPicker(
      {super.key,
      required this.name,
      required this.candidates,
      required this.books,
      this.selectedId});
  final String name;
  final List<Gift> candidates;
  final Map<int, EventBook?> books;
  final int? selectedId;
  @override
  State<GiftLinkPicker> createState() => _GiftLinkPickerState();
}

class _GiftLinkPickerState extends State<GiftLinkPicker> {
  int? _selected;
  bool _available(Gift gift) =>
      gift.eventBookId == null ||
      (widget.books[gift.eventBookId] != null &&
          !widget.books[gift.eventBookId]!.isClosed);

  @override
  void initState() {
    super.initState();
    if (widget.candidates
        .any((gift) => gift.id == widget.selectedId && _available(gift))) {
      _selected = widget.selectedId;
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const LedgerSheetHandle(),
          Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 12),
              child: Row(children: [
                Expanded(
                    child: Text('${widget.name}的往来',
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
            itemCount: widget.candidates.length + 1,
            itemBuilder: (context, index) {
              final gift = index == 0 ? null : widget.candidates[index - 1];
              final enabled = gift == null || _available(gift);
              final selected = _selected == gift?.id;
              return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: selected
                        ? LedgerColors.of(context).redSoft
                        : LedgerColors.of(context).surface,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      key: ValueKey('link-choice-${gift?.id ?? 'independent'}'),
                      onTap: !enabled
                          ? null
                          : () => setState(() => _selected = gift?.id),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : enabled
                                          ? Icons.circle_outlined
                                          : Icons.lock_outline,
                                  color: selected
                                      ? LedgerColors.of(context).red
                                      : LedgerColors.of(context).muted,
                                  size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(
                                        gift == null
                                            ? '独立记录'
                                            : '${gift.eventType} · ${gift.isReceived ? '收礼' : '送礼'} ¥${formatMoney(gift.amount)}',
                                        style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w600,
                                            color: enabled
                                                ? LedgerColors.of(context).ink
                                                : LedgerColors.of(context)
                                                    .muted)),
                                    if (gift != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                          '${DateFormat('yyyy-MM-dd').format(gift.date)}'
                                          '${gift.eventBookId == null ? '' : ' · ${widget.books[gift.eventBookId]?.name ?? '活动已不存在'}'}',
                                          style: TextStyle(
                                              color: LedgerColors.of(context)
                                                  .muted,
                                              height: 1.5)),
                                      if (!enabled)
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(top: 6),
                                            child: Text('请先在活动簿中重新开启',
                                                style: TextStyle(
                                                    color:
                                                        LedgerColors.of(context)
                                                            .red))),
                                    ],
                                  ])),
                            ],
                          )),
                    ),
                  ));
            },
          )),
          LedgerBottomBar(
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (!SecurityService().isUnlocked.value) return;
                      final selected = _selected == null
                          ? null
                          : widget.candidates
                              .firstWhere((gift) => gift.id == _selected);
                      Navigator.pop(context, GiftLinkChoice(selected));
                    },
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 50),
                        shape: ledgerButtonShape),
                    child: Text(_selected == null ? '独立记一笔' : '使用此关联'),
                  ))),
        ]),
      );
}
