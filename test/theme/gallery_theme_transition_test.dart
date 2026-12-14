import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/attachments/gallery_theme_delegate.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

AssetEntity _asset(String id) =>
    AssetEntity(id: id, typeInt: 1, width: 800, height: 600);

// 仅替换设备图片解码；主题订阅、路由和插件状态仍走生产 delegate。
class _PreviewDelegate extends ReceiptGalleryViewerDelegate {
  _PreviewDelegate(
      {required super.provider,
      required super.selectorProvider,
      required super.previewAssets,
      required super.selectedAssets})
      : super(initialTheme: AppTheme.lightTheme, currentIndex: 1);

  @override
  Widget assetPageBuilder(BuildContext context, int index) =>
      Center(child: Text('图片 $index'));

  @override
  Widget bottomDetailBuilder(BuildContext context) => const SizedBox.shrink();
}

void main() {
  const channel = MethodChannel('com.fluttercandies/photo_manager');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => true);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('相册打开中主题切换保持同一选择器和已选照片', (tester) async {
    final photo = _asset('selected');
    final provider = DefaultAssetPickerProvider.forTest(
      maxAssets: 1,
      selectedAssets: [photo],
    )..isAssetsEmpty = true;
    final delegate = ReceiptGalleryPickerDelegate(
      provider: provider,
      initialPermission: PermissionState.authorized,
      initialTheme: AppTheme.lightTheme,
    );
    final picker = buildReceiptGalleryPicker(
      permission: const PermissionRequestOption(),
      delegate: delegate,
    );
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);
    await tester.pumpWidget(_app(mode, picker));
    await tester.pumpAndSettle();
    final state = tester.state(find.byWidget(picker));
    for (final next in [ThemeMode.dark, ThemeMode.light]) {
      mode.value = next;
      await tester.pumpAndSettle();
      expect(delegate.theme.brightness,
          next == ThemeMode.dark ? Brightness.dark : Brightness.light);
      expect(
          delegate.theme.scaffoldBackgroundColor,
          next == ThemeMode.dark
              ? AppColors.dark.background
              : AppColors.light.background);
      expect(tester.state(find.byWidget(picker)), same(state));
      expect(delegate.provider, same(provider));
      expect(provider.selectedAssets, [photo]);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('照片预览切换主题保留当前页和选择状态', (tester) async {
    final assets = [_asset('first'), _asset('second')];
    final selector = DefaultAssetPickerProvider.forTest(
        maxAssets: 1, selectedAssets: [assets.last]);
    addTearDown(selector.dispose);
    final provider =
        AssetPickerViewerProvider<AssetEntity>([assets.last], maxAssets: 1);
    final delegate = _PreviewDelegate(
        provider: provider,
        selectorProvider: selector,
        previewAssets: assets,
        selectedAssets: [assets.last]);
    final viewer = buildReceiptGalleryViewer(delegate);
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);
    await tester.pumpWidget(_app(mode, viewer));
    await tester.pumpAndSettle();
    final state = tester.state(find.byWidget(viewer));
    for (final next in [ThemeMode.dark, ThemeMode.light]) {
      mode.value = next;
      await tester.pumpAndSettle();
      expect(delegate.themeData.brightness,
          next == ThemeMode.dark ? Brightness.dark : Brightness.light);
      expect(delegate.currentIndex, 1);
      expect(tester.state(find.byWidget(viewer)), same(state));
      expect(delegate.provider, same(provider));
      expect(provider.currentlySelectedAssets, [assets.last]);
      expect(selector.selectedAssets, [assets.last]);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 60)));
}

Widget _app(ValueNotifier<ThemeMode> mode, Widget child) =>
    ValueListenableBuilder(
      valueListenable: mode,
      builder: (context, value, _) => MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: value,
        home: child,
      ),
    );
