import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../../theme/app_colors.dart';
import '../../theme/theme_data.dart';

/// 明确泛型，避免插件 initState 的协变检查收到 dynamic 状态实例。
AssetPicker<AssetEntity, AssetPathEntity, ReceiptGalleryPickerDelegate>
    buildReceiptGalleryPicker({
  required PermissionRequestOption permission,
  required ReceiptGalleryPickerDelegate delegate,
}) =>
        AssetPicker<AssetEntity, AssetPathEntity, ReceiptGalleryPickerDelegate>(
          permissionRequestOption: permission,
          builder: delegate,
        );

AssetPickerViewer<AssetEntity, AssetPathEntity,
        AssetPickerViewerProvider<AssetEntity>, ReceiptGalleryViewerDelegate>
    buildReceiptGalleryViewer(ReceiptGalleryViewerDelegate delegate) =>
        AssetPickerViewer<
            AssetEntity,
            AssetPathEntity,
            AssetPickerViewerProvider<AssetEntity>,
            ReceiptGalleryViewerDelegate>(
          builder: delegate,
        );

/// 相册和预览页都由应用当前主题构造，保留插件的控件及选图行为。
ThemeData buildReceiptGalleryTheme(ThemeData appTheme) {
  final colors = appTheme.extension<AppColors>() ??
      (appTheme.brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light);
  final base = AssetPicker.themeData(colors.primary,
      light: appTheme.brightness == Brightness.light);
  return base.copyWith(
    scaffoldBackgroundColor: colors.background,
    canvasColor: colors.surface,
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: colors.background,
      foregroundColor: colors.textPrimary,
      systemOverlayStyle: themeOverlayStyle(appTheme.brightness),
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    bottomAppBarTheme: base.bottomAppBarTheme.copyWith(
      color: colors.surface,
      elevation: 0,
    ),
    colorScheme: base.colorScheme.copyWith(
      primary: colors.primary,
      secondary: colors.primary,
      onPrimary: appTheme.colorScheme.onPrimary,
      onSecondary: appTheme.colorScheme.onPrimary,
      onSurface: colors.textPrimary,
      surface: colors.background,
    ),
    checkboxTheme: base.checkboxTheme.copyWith(
      checkColor: WidgetStatePropertyAll(appTheme.colorScheme.onPrimary),
      fillColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? colors.primary : null),
    ),
  );
}

/// 插件把正文色硬编码给按钮文案，仅重着色文案，原确认回调完整保留。
Widget _readableConfirmButton(MaterialButton original, Color foreground) =>
    MaterialButton(
      onPressed: original.onPressed,
      onLongPress: original.onLongPress,
      minWidth: original.minWidth,
      height: original.height,
      padding: original.padding,
      color: original.color,
      disabledColor: original.disabledColor,
      shape: original.shape,
      materialTapTargetSize: original.materialTapTargetSize,
      child: original.onPressed == null || original.child == null
          ? original.child
          : ColorFiltered(
              colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
              child: original.child,
            ),
    );

/// 在原有选择器状态上更新主题，不重建相册、滚动位置或已选图片。
class ReceiptGalleryPickerDelegate
    extends DefaultAssetPickerBuilderDelegate<DefaultAssetPickerProvider> {
  ReceiptGalleryPickerDelegate({
    required super.provider,
    required super.initialPermission,
    required ThemeData initialTheme,
    super.locale,
  })  : _theme = buildReceiptGalleryTheme(initialTheme),
        super(
          gridCount: 3,
          pickerTheme: buildReceiptGalleryTheme(initialTheme),
          gridThumbnailSize: const ThumbnailSize.square(260),
          previewThumbnailSize: const ThumbnailSize(1280, 1280),
          textDelegate: const AssetPickerTextDelegate(),
          enableLivePhoto: false,
        );

  ThemeData _theme;

  @override
  ThemeData get theme => _theme;

  @override
  Color get themeColor => _theme.colorScheme.secondary;

  @override
  Widget build(BuildContext context) {
    _theme = buildReceiptGalleryTheme(Theme.of(context));
    return super.build(context);
  }

  @override
  Widget confirmButton(BuildContext context) {
    final original =
        super.confirmButton(context) as Consumer<DefaultAssetPickerProvider>;
    return Consumer<DefaultAssetPickerProvider>(
      builder: (context, provider, child) => _readableConfirmButton(
        original.builder(context, provider, child) as MaterialButton,
        theme.colorScheme.onSecondary,
      ),
    );
  }

  @override
  Widget selectIndicator(BuildContext context, int index, AssetEntity asset) =>
      IconTheme.merge(
        data: IconThemeData(color: theme.colorScheme.onSecondary),
        child: super.selectIndicator(context, index, asset),
      );

  @override
  Future<void> viewAsset(
      BuildContext context, int? index, AssetEntity currentAsset) async {
    if (!provider.selectedAssets.contains(currentAsset) &&
        provider.selectedMaximumAssets) {
      return;
    }
    final reverse = effectiveShouldRevertGrid(context);
    final selected = provider.selectedAssets;
    final assets = index == null
        ? (reverse ? selected.reversed.toList(growable: false) : selected)
        : provider.currentAssets;
    if (assets.isEmpty) return;
    final currentIndex = index == null
        ? selected.indexOf(currentAsset)
        : (reverse ? assets.length - index - 1 : index);
    final delegate = ReceiptGalleryViewerDelegate(
      provider: AssetPickerViewerProvider<AssetEntity>(selected,
          maxAssets: provider.maxAssets),
      selectorProvider: provider,
      initialTheme: theme,
      previewAssets: assets,
      currentIndex: currentIndex,
      selectedAssets: selected,
      shouldReversePreview: reverse,
    );
    // 预览复用插件状态和确认行为；与默认预览一样，不再次请求权限。
    final result = await Navigator.of(context).push<List<AssetEntity>>(
      AssetPickerViewerPageRoute<List<AssetEntity>>(
          builder: (_) => buildReceiptGalleryViewer(delegate)),
    );
    if (result != null && context.mounted) {
      await Navigator.of(context).maybePop(result);
    }
  }
}

/// 预览页单独订阅路由主题，切换时保持当前图片、缩放和选择状态。
class ReceiptGalleryViewerDelegate
    extends DefaultAssetPickerViewerBuilderDelegate<
        AssetPickerViewerProvider<AssetEntity>, DefaultAssetPickerProvider> {
  ReceiptGalleryViewerDelegate({
    required super.provider,
    required super.selectorProvider,
    required ThemeData initialTheme,
    required super.previewAssets,
    required super.currentIndex,
    required super.selectedAssets,
    super.shouldReversePreview,
  })  : _theme = initialTheme,
        super(
          themeData: initialTheme,
          maxAssets: selectorProvider?.maxAssets,
          previewThumbnailSize: const ThumbnailSize(1280, 1280),
          enableLivePhoto: false,
        );

  ThemeData _theme;

  @override
  ThemeData get themeData => _theme;

  @override
  Widget build(BuildContext context) {
    _theme = buildReceiptGalleryTheme(Theme.of(context));
    return super.build(context);
  }

  @override
  Widget confirmButton(BuildContext context) {
    final original = super.confirmButton(context)
        as Consumer<AssetPickerViewerProvider<AssetEntity>?>;
    return Consumer<AssetPickerViewerProvider<AssetEntity>?>(
      builder: (context, provider, child) => _readableConfirmButton(
        original.builder(context, provider, child) as MaterialButton,
        themeData.colorScheme.onSecondary,
      ),
    );
  }

  @override
  Widget selectButton(BuildContext context) => StreamBuilder<int>(
        initialData: currentIndex,
        stream: pageStreamController.stream,
        builder: (context, _) =>
            Consumer<AssetPickerViewerProvider<AssetEntity>?>(
          builder: (context, provider, _) {
            final selected =
                provider?.currentlySelectedAssets.contains(currentAsset) ??
                    false;
            return IconTheme.merge(
              data: IconThemeData(
                color: selected
                    ? themeData.colorScheme.onSecondary
                    : themeData.iconTheme.color,
              ),
              child: super.selectButton(context),
            );
          },
        ),
      );
}
