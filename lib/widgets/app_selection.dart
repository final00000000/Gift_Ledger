import 'ledger/ledger_design.dart';
import 'package:flutter/material.dart';

class AppChoice<T> {
  const AppChoice({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.enabled = true,
  });

  final T value;
  final Widget label;
  final Widget? subtitle;
  final IconData? icon;
  final bool enabled;
}

Future<T?> showAppChoiceSheet<T>({
  required BuildContext context,
  required String title,
  required List<AppChoice<T>> choices,
  T? selected,
  String? subtitle,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (sheetContext) => _SwipeableChoiceSheet<T>(
      title: title,
      subtitle: subtitle,
      choices: choices,
      selected: selected,
    ),
  );
}

/// 支持全弹窗下拉关闭的选择面板：
/// 当选项列表处于顶部（或未超出高度）时，在面板任意位置向下滑动都能跟手拖走关闭；
/// 否则正常滚动选项列表。
class _SwipeableChoiceSheet<T> extends StatefulWidget {
  const _SwipeableChoiceSheet({
    required this.title,
    required this.choices,
    this.selected,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<AppChoice<T>> choices;
  final T? selected;

  @override
  State<_SwipeableChoiceSheet<T>> createState() =>
      _SwipeableChoiceSheetState<T>();
}

class _SwipeableChoiceSheetState<T> extends State<_SwipeableChoiceSheet<T>>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _snapBackController;
  Animation<double>? _snapBackAnimation;

  double _dragOffset = 0;
  bool _isDraggingSheet = false;
  int? _activePointer;
  Offset? _lastPointerPosition;
  double _lastDeltaY = 0;
  int _lastEventMicros = 0;
  double _velocityY = 0;

  static const double _dismissDistance = 92;
  static const double _dismissVelocity = 650;

  @override
  void initState() {
    super.initState();
    _snapBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    )..addListener(() {
        if (_snapBackAnimation != null && mounted) {
          setState(() => _dragOffset = _snapBackAnimation!.value);
        }
      });
  }

  @override
  void dispose() {
    _snapBackController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool get _isListAtTop =>
      !_scrollController.hasClients || _scrollController.offset <= 0.5;

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointer != null) return;
    _snapBackController.stop();
    _activePointer = event.pointer;
    _lastPointerPosition = event.position;
    _lastEventMicros = event.timeStamp.inMicroseconds;
    _lastDeltaY = 0;
    _velocityY = 0;
    _isDraggingSheet = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final previous = _lastPointerPosition;
    _lastPointerPosition = event.position;
    if (previous == null) return;

    final dx = event.position.dx - previous.dx;
    final dy = event.position.dy - previous.dy;
    final dtMicros = event.timeStamp.inMicroseconds - _lastEventMicros;
    _lastEventMicros = event.timeStamp.inMicroseconds;
    if (dtMicros > 0) {
      _velocityY = dy / (dtMicros / 1000000.0);
    }
    _lastDeltaY = dy;

    if (!_isDraggingSheet) {
      if (dy > 2 && dy.abs() > dx.abs() * 1.1 && _isListAtTop) {
        _isDraggingSheet = true;
      } else {
        return;
      }
    }

    final next = (_dragOffset + dy).clamp(0.0, 560.0);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _handlePointerFinish(int pointer) {
    if (pointer != _activePointer) return;
    _activePointer = null;
    _lastPointerPosition = null;
    if (!_isDraggingSheet) return;
    _isDraggingSheet = false;

    final shouldDismiss = _dragOffset >= _dismissDistance ||
        (_dragOffset >= 32 &&
            _lastDeltaY >= 0 &&
            _velocityY >= _dismissVelocity);
    if (shouldDismiss) {
      Navigator.of(context).pop();
      return;
    }

    _snapBackAnimation = Tween<double>(begin: _dragOffset, end: 0).animate(
      CurvedAnimation(parent: _snapBackController, curve: Curves.easeOutCubic),
    );
    _snapBackController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: (e) => _handlePointerFinish(e.pointer),
      onPointerCancel: (e) => _handlePointerFinish(e.pointer),
      child: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: Material(
          color: LedgerColors.of(context).surface,
          surfaceTintColor: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.78,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 4),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: LedgerColors.of(context)
                          .muted
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 14, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: LedgerColors.of(context).ink,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (widget.subtitle != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  widget.subtitle!,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: LedgerColors.of(context).muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: '关闭',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            backgroundColor: LedgerColors.of(context).inset,
                            foregroundColor: LedgerColors.of(context).muted,
                            shape: const CircleBorder(),
                          ),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: LedgerColors.of(context).line,
                  ),
                  Flexible(
                    child: IgnorePointer(
                      ignoring: _isDraggingSheet,
                      child: ListView.separated(
                        controller: _scrollController,
                        shrinkWrap: true,
                        physics: _isDraggingSheet
                            ? const NeverScrollableScrollPhysics()
                            : const ClampingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        itemCount: widget.choices.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final choice = widget.choices[index];
                          final active = choice.value == widget.selected;
                          final enabled = choice.enabled;
                          return Material(
                            color: active
                                ? LedgerColors.of(context).redSoft
                                : LedgerColors.of(context).paper,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: active
                                    ? LedgerColors.of(context)
                                        .red
                                        .withValues(alpha: 0.28)
                                    : LedgerColors.of(context).line,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: enabled
                                  ? () => Navigator.pop(context, choice.value)
                                  : null,
                              child: Opacity(
                                opacity: enabled ? 1 : 0.45,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      if (choice.icon != null) ...[
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: active
                                                ? LedgerColors.of(context)
                                                    .red
                                                    .withValues(alpha: 0.12)
                                                : LedgerColors.of(context)
                                                    .surface,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            choice.icon,
                                            size: 18,
                                            color: active
                                                ? LedgerColors.of(context).red
                                                : LedgerColors.of(context)
                                                    .muted,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                      ],
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            DefaultTextStyle.merge(
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: active
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                height: 1.35,
                                                color: active
                                                    ? LedgerColors.of(context)
                                                        .red
                                                    : LedgerColors.of(context)
                                                        .ink,
                                              ),
                                              child: choice.label,
                                            ),
                                            if (choice.subtitle != null) ...[
                                              const SizedBox(height: 4),
                                              DefaultTextStyle.merge(
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  height: 1.45,
                                                  color:
                                                      LedgerColors.of(context)
                                                          .muted,
                                                ),
                                                child: choice.subtitle!,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (active) ...[
                                        const SizedBox(width: 12),
                                        Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            color: LedgerColors.of(context).red,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.check_rounded,
                                            color:
                                                LedgerColors.of(context).onRed,
                                            size: 14,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 表单内的选择入口；长内容在独立面板展示，避免下拉菜单截断。
class AppSelectionField<T> extends StatelessWidget {
  const AppSelectionField({
    super.key,
    this.initialValue,
    required this.items,
    required this.onChanged,
    this.decoration = const InputDecoration(),
    this.style,
    this.sheetSubtitle,
    this.itemIcons,
    this.compactTile = false,
    this.leadingIcon,
    this.tileColor,
    this.tileShadow,
  });

  final T? initialValue;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final InputDecoration decoration;
  final TextStyle? style;
  final String? sheetSubtitle;
  final Map<T, IconData>? itemIcons;
  final bool compactTile;
  final IconData? leadingIcon;
  final Color? tileColor;
  final List<BoxShadow>? tileShadow;

  Future<void> _openSheet(BuildContext context) async {
    final value = await showAppChoiceSheet<T>(
      context: context,
      title: decoration.labelText ?? '请选择',
      subtitle: sheetSubtitle,
      selected: initialValue,
      choices: [
        for (final item in items)
          if (item.value != null)
            AppChoice(
              value: item.value as T,
              label: item.child,
              icon: itemIcons?[item.value as T],
              enabled: item.enabled,
            ),
      ],
    );
    if (value != null && context.mounted) onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final current =
        items.where((item) => item.value == initialValue).firstOrNull;

    if (compactTile) {
      return Semantics(
        button: true,
        enabled: onChanged != null,
        label: decoration.labelText,
        child: Container(
          decoration: BoxDecoration(
            color: tileColor ?? LedgerColors.of(context).paper,
            borderRadius: BorderRadius.circular(16),
            boxShadow: tileShadow,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onChanged == null ? null : () => _openSheet(context),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    if (leadingIcon != null) ...[
                      Icon(leadingIcon,
                          size: 18, color: LedgerColors.of(context).muted),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (decoration.labelText != null)
                            Text(
                              decoration.labelText!,
                              style: TextStyle(
                                fontSize: 10,
                                color: LedgerColors.of(context).muted,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          DefaultTextStyle.merge(
                            style: style ??
                                TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: LedgerColors.of(context).ink,
                                ),
                            child: current?.child ?? const Text('请选择'),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: LedgerColors.of(context).muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      enabled: onChanged != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onChanged == null ? null : () => _openSheet(context),
          child: InputDecorator(
            isEmpty: current == null,
            decoration: decoration.copyWith(
              enabled: onChanged != null,
              suffixIcon: Icon(
                Icons.expand_more_rounded,
                color: LedgerColors.of(context).muted,
              ),
            ),
            child: DefaultTextStyle.merge(
              style: style ??
                  TextStyle(fontSize: 16, color: LedgerColors.of(context).ink),
              child: current?.child ?? const Text('请选择'),
            ),
          ),
        ),
      ),
    );
  }
}

class AppMenuButton<T> extends StatelessWidget {
  const AppMenuButton({
    super.key,
    required this.itemBuilder,
    required this.onSelected,
    this.tooltip = '更多操作',
    this.initialValue,
    this.enabled = true,
    this.child,
    this.icon,
  });

  final PopupMenuItemBuilder<T> itemBuilder;
  final ValueChanged<T> onSelected;
  final String tooltip;
  final T? initialValue;
  final bool enabled;
  final Widget? child;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    Future<void> open() async {
      final entries =
          itemBuilder(context).whereType<PopupMenuItem<T>>().toList();
      final result = await showAppChoiceSheet<T>(
        context: context,
        title: tooltip,
        selected: initialValue,
        choices: [
          for (final item in entries)
            if (item.value != null)
              AppChoice(
                value: item.value as T,
                label: item.child ?? const SizedBox.shrink(),
                enabled: item.enabled,
              ),
        ],
      );
      if (result != null && context.mounted) onSelected(result);
    }

    if (child != null) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: enabled ? open : null,
          borderRadius: BorderRadius.circular(16),
          child: child,
        ),
      );
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: enabled ? open : null,
      icon: icon ?? const Icon(Icons.more_horiz_rounded),
    );
  }
}
