import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/widgets/contacts/contact_components.dart';

void main() {
  test('按姓名和别名搜索，同名联系人始终返回各自身份', () {
    final index = ContactSearchIndex([
      Guest(id: 1, name: '张三', relationship: '亲戚', aliases: ['大舅']),
      Guest(id: 2, name: '张三', relationship: '同事', aliases: ['Jason']),
    ]);
    expect(index.search('张三').map((guest) => guest.id), [1, 2]);
    expect(index.search(' 大舅 ').single.id, 1);
    expect(index.search('jAsOn').single.id, 2);
    expect(index.search('不存在'), isEmpty);
    expect(index.search('').length, 2);
  });
}
