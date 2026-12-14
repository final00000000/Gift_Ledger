import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/attachments/gallery_picker_io.dart';
import 'package:gift_ledger/widgets/attachments/gallery_theme_delegate.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

typedef _Picker
    = AssetPicker<AssetEntity, AssetPathEntity, ReceiptGalleryPickerDelegate>;
typedef _Viewer = AssetPickerViewer<AssetEntity, AssetPathEntity,
    AssetPickerViewerProvider<AssetEntity>, ReceiptGalleryViewerDelegate>;

final _pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aS2kAAAAASUVORK5CYII=');
AssetEntity _photo() => AssetEntity(
    id: 'receipt', typeInt: 1, width: 1, height: 1, mimeType: 'image/png');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.fluttercandies/photo_manager');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            channel,
            (call) async => switch (call.method) {
                  'requestPermissionExtend' ||
                  'getPermissionState' =>
                    PermissionState.authorized.index,
                  'getAssetPathList' => {'data': <Object>[]},
                  'getThumb' || 'getOriginBytes' => _pixel,
                  'getFullFile' => null,
                  _ => true,
                });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  for (final initial in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('生产相册入口 ${initial.name} 可打开空图库、切换和取消', (tester) async {
      final mode = ValueNotifier(initial);
      addTearDown(mode.dispose);
      Uint8List? result;
      var completed = false;
      await tester.pumpWidget(_app(
          mode,
          Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () async {
                          result = await pickReceiptImageFromGallery(context);
                          completed = true;
                        },
                        child: const Text('凭证相册')),
                  ))));
      await tester.tap(find.text('凭证相册'));
      await tester.pumpAndSettle();
      expect(find.byType(_Picker), findsOneWidget);
      expect(tester.takeException(), isNull);
      final picker = tester.widget<_Picker>(find.byType(_Picker));
      mode.value = initial == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
      await tester.pumpAndSettle();
      expect(picker.builder.theme.brightness,
          mode.value == ThemeMode.dark ? Brightness.dark : Brightness.light);
      Navigator.of(tester.element(find.byType(_Picker))).pop();
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(result, isNull);
    }, timeout: const Timeout(Duration(seconds: 60)));

    testWidgets('生产相册预览 ${initial.name} 保留勾选和确认回传', (tester) async {
      final photo = _photo();
      final provider = DefaultAssetPickerProvider.forTest(
          maxAssets: 1, selectedAssets: [photo])
        ..isAssetsEmpty = true
        ..hasAssetsToDisplay = true;
      final delegate = ReceiptGalleryPickerDelegate(
          provider: provider,
          initialPermission: PermissionState.authorized,
          initialTheme: AppTheme.lightTheme);
      final mode = ValueNotifier(initial);
      addTearDown(mode.dispose);
      List<AssetEntity>? result;
      await tester.pumpWidget(_app(
          mode,
          Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () async {
                          result = await Navigator.of(context)
                              .push<List<AssetEntity>>(MaterialPageRoute(
                                  builder: (_) => buildReceiptGalleryPicker(
                                      permission:
                                          const PermissionRequestOption(),
                                      delegate: delegate)));
                        },
                        child: const Text('打开选择器')),
                  ))));
      await tester.tap(find.text('打开选择器'));
      await tester.pumpAndSettle();
      _expectConfirmContrast(tester, delegate.theme);
      final previewFuture =
          delegate.viewAsset(tester.element(find.byType(_Picker)), null, photo);
      await tester.pumpAndSettle();
      expect(find.byType(_Viewer), findsOneWidget);
      expect(tester.takeException(), isNull);
      final viewer = tester.widget<_Viewer>(find.byType(_Viewer));
      final state = tester.state(find.byType(_Viewer));
      for (final next in [ThemeMode.dark, ThemeMode.light]) {
        mode.value = next;
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(_Viewer)), same(state));
        expect(viewer.builder.currentIndex, 0);
        expect(viewer.builder.provider!.currentlySelectedAssets, [photo]);
        _expectConfirmContrast(tester, viewer.builder.themeData);
        final box = find.byType(Checkbox);
        expect(box, findsOneWidget);
        expect(tester.widget<Checkbox>(box).value, isTrue);
        final theme = Theme.of(tester.element(box)).checkboxTheme;
        expect(
            _contrast(theme.checkColor!.resolve({WidgetState.selected})!,
                theme.fillColor!.resolve({WidgetState.selected})!),
            greaterThanOrEqualTo(4.5));
      }
      await tester.tap(find
          .byWidgetPredicate(
              (widget) => widget is MaterialButton && widget.onPressed != null)
          .last);
      await tester.pumpAndSettle();
      await previewFuture;
      expect(result, [photo]);
      expect(find.byType(_Viewer), findsNothing);
      expect(find.byType(_Picker), findsNothing);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 60)));

    testWidgets('网格勾号 ${initial.name} 与选中圆点保持足够对比', (tester) async {
      final photo = _photo();
      final provider = DefaultAssetPickerProvider.forTest(
          maxAssets: 1, selectedAssets: [photo]);
      addTearDown(provider.dispose);
      final theme =
          initial == ThemeMode.dark ? AppTheme.darkTheme : AppTheme.lightTheme;
      final delegate = ReceiptGalleryPickerDelegate(
          provider: provider,
          initialPermission: PermissionState.authorized,
          initialTheme: theme);
      await tester.pumpWidget(MaterialApp(
        theme: buildReceiptGalleryTheme(theme),
        home: ChangeNotifierProvider<DefaultAssetPickerProvider>.value(
          value: provider,
          child: Scaffold(
              body: Builder(
                  builder: (context) => Stack(children: [
                        delegate.selectIndicator(context, 0, photo),
                      ]))),
        ),
      ));
      await tester.pumpAndSettle();
      final check = find.byIcon(Icons.check);
      expect(check, findsOneWidget);
      final foreground = IconTheme.of(tester.element(check)).color!;
      final background = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .map((w) => w.decoration)
          .whereType<BoxDecoration>()
          .singleWhere((decoration) => decoration.shape == BoxShape.circle)
          .color!;
      expect(_contrast(foreground, background), greaterThanOrEqualTo(4.5));
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}

void _expectConfirmContrast(WidgetTester tester, ThemeData theme) {
  final buttonFinder = find
      .byWidgetPredicate(
          (widget) => widget is MaterialButton && widget.onPressed != null)
      .last;
  final button = tester.widget<MaterialButton>(buttonFinder);
  final filter = tester.widget<ColorFiltered>(
      find.descendant(of: buttonFinder, matching: find.byType(ColorFiltered)));
  expect(filter.colorFilter,
      ColorFilter.mode(theme.colorScheme.onSecondary, BlendMode.srcIn));
  expect(_contrast(theme.colorScheme.onSecondary, button.color!),
      greaterThanOrEqualTo(4.5));
}

double _contrast(Color a, Color b) {
  final values = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (values.last + .05) / (values.first + .05);
}

Widget _app(ValueNotifier<ThemeMode> mode, Widget home) =>
    ValueListenableBuilder(
      valueListenable: mode,
      builder: (context, mode, _) => MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: mode,
        home: home,
      ),
    );
