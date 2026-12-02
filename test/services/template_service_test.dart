import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/template_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('首次使用提供八种不同风格', () async {
    SharedPreferences.setMockInitialValues({});
    final templates = await TemplateService().getTemplates();
    expect(templates, hasLength(8));
    expect(templates.map(TemplateService.styleFor).toSet(), hasLength(8));
  });

  test('升级补充风格，保留自定义内容且不会每次恢复删除项', () async {
    const custom = '{对方}，周末来喝茶吧。';
    SharedPreferences.setMockInitialValues({
      'reminderTemplates': jsonEncode([custom])
    });
    final service = TemplateService();
    final upgraded = await service.getTemplates();
    expect(upgraded.first, custom);
    expect(upgraded, hasLength(9));
    await service.deleteTemplate(1);
    expect(await service.getTemplates(), hasLength(8));
    expect((await service.getTemplates()).first, custom);
  });

  test('主动清空模板不会被升级覆盖', () async {
    SharedPreferences.setMockInitialValues({'reminderTemplates': '[]'});
    expect(await TemplateService().getTemplates(), isEmpty);
  });

  test('可保存超过五条，不静默截断超限内容', () async {
    SharedPreferences.setMockInitialValues({});
    final service = TemplateService();
    final templates = List.generate(20, (i) => '自定义 $i');
    await service.saveTemplates(templates);
    expect(await service.getTemplates(), templates);
    expect(await service.addTemplate('第21条'), isFalse);
    await expectLater(
        service.saveTemplates([...templates, '第21条']), throwsFormatException);
    expect(await service.getTemplates(), templates);
  });
}
