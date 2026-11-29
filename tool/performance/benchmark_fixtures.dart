import 'dart:math' as math;

import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';

/// 固定数据分布，保证不同版本使用同一份压测输入；全部为虚构记录。
class BenchmarkFixture {
  BenchmarkFixture(int count) {
    final guestCount = math.max(1, math.min(count ~/ 10, 5000));
    guests = List.generate(
      guestCount,
      (index) => Guest(
        id: index + 1,
        name: '压测联系人${index.toString().padLeft(5, '0')}',
        relationship:
            RelationshipTypes.all[index % RelationshipTypes.all.length],
      ),
      growable: false,
    );
    const amounts = [100.0, 200.0, 500.0, 800.0, 1000.0, 2000.0];
    final records = List.generate(
      count,
      (index) => Gift(
        id: index + 1,
        guestId: index % guestCount + 1,
        amount: amounts[index % amounts.length],
        isReceived: index.isEven,
        eventType: EventTypes.all[index % EventTypes.all.length],
        date: DateTime(2021, 1, 1).add(
          Duration(days: (index * 97) % 1800, minutes: index % 1440),
        ),
        note: '压测备注 ${index % 17}',
        isReturned: index % 3 == 0,
      ),
      growable: false,
    )..sort((a, b) => b.date.compareTo(a.date));
    // 与生产 getAllGifts 的日期倒序结果保持一致，生成成本不计入测量。
    gifts = List.unmodifiable(records);
  }

  late final List<Guest> guests;
  late final List<Gift> gifts;
}
