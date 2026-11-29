import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/add_record_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/add_record/record_note_field.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../add_record_screen_note_guard_test.dart' show RecordingStorageService;

const _initialName = '预填隐私联系人';
const _draftName = '未保存联系人';
const _draftNote = '未保存联系人收到768元';
const _suggestedName = '候选联系人甲';

class _SuggestionStorage extends RecordingStorageService {
  @override
  Future<List<Guest>> getAllGuests() async => [
        Guest(id: 2, name: _suggestedName, relationship: '朋友'),
      ];
}

Finder get _nameField => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == '联系人姓名',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final security = SecurityService();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(security.unlock);
  tearDown(security.lock);

  for (final isEditing in [false, true]) {
    testWidgets('${isEditing ? '编辑' : '预填'}表单重锁隐藏输入与读屏且恢复原草稿', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await _pumpForm(tester, isEditing: isEditing);
        expect(find.text(_initialName), findsOneWidget);
        final nameController = tester.widget<TextField>(_nameField).controller;
        await tester.enterText(_nameField, _draftName);
        await tester.enterText(
            find.byKey(RecordNoteField.fieldKey), _draftNote);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        security.lock();
        await tester.pump();
        _expectFormHidden();

        security.unlock();
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(_nameField).controller,
            same(nameController));
        expect(nameController?.text, _draftName);
        expect(find.text(_draftName), findsOneWidget);
        expect(find.text(_draftNote), findsOneWidget);
        expect(find.text('768'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('姓名建议浮层在重锁时撤下，解锁保留输入且不自动弹出旧建议', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: AddRecordScreen(storageService: _SuggestionStorage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(_nameField, '候选');
      await tester.pump();
      expect(find.text(_suggestedName), findsOneWidget);
      expect(find.byIcon(Icons.person_search_rounded), findsOneWidget);

      security.lock();
      await tester.pump();
      _expectFormHidden();
      expect(find.text(_suggestedName), findsNothing);
      expect(find.byIcon(Icons.person_search_rounded), findsNothing);
      expect(find.bySemanticsLabel(RegExp(_suggestedName)), findsNothing);

      security.unlock();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_nameField).controller?.text, '候选');
      expect(find.byIcon(Icons.person_search_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}

Future<void> _pumpForm(WidgetTester tester, {required bool isEditing}) async {
  final storage = RecordingStorageService();
  await tester.pumpWidget(
    MaterialApp(
      home: AddRecordScreen(
        storageService: storage,
        prefillGuestName: isEditing ? null : _initialName,
        prefillAmount: isEditing ? null : 768,
        editingGuest: isEditing
            ? Guest(id: 1, name: _initialName, relationship: '朋友')
            : null,
        editingGift: isEditing
            ? Gift(
                id: 1,
                guestId: 1,
                amount: 768,
                isReceived: true,
                eventType: EventTypes.wedding,
                date: DateTime(2026, 3, 24),
                note: '原备注',
              )
            : null,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectFormHidden() {
  expect(find.byType(EditableText), findsNothing);
  expect(find.text(_initialName), findsNothing);
  expect(find.text(_draftName), findsNothing);
  expect(find.text(_draftNote), findsNothing);
  expect(find.text('768'), findsNothing);
  expect(find.bySemanticsLabel(RegExp('$_initialName|$_draftName|768')),
      findsNothing);
  expect(find.text('姓名和金额已隐藏，填写内容已保留'), findsOneWidget);
}
