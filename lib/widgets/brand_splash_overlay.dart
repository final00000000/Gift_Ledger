import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import '../theme/app_theme.dart';

/// 统一开屏过渡层：
/// 1. 预解码 Logo 图片后再撤掉原生 Splash，避免首帧空白或闪一下；
/// 2. Logo 严格锚定在屏幕正中，与原生系统开屏图标对齐，文字从 Logo 下方柔和浮现，避免 Logo 上跳；
/// 3. 淡出完成后彻底移出渲染树，不留常驻开销。
class BrandSplashOverlay extends StatefulWidget {
  const BrandSplashOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<BrandSplashOverlay> createState() => _BrandSplashOverlayState();
}

class _BrandSplashOverlayState extends State<BrandSplashOverlay>
    with SingleTickerProviderStateMixin {
  static const _logoAsset = AssetImage('assets/splash/logo.png');

  late final AnimationController _controller;
  late final Animation<double> _textOpacity;
  late final Animation<double> _textSlide;
  late final Animation<double> _overlayOpacity;
  bool _dismissed = false;
  bool _started = false;
  Timer? _startTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    );
    _textOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );
    _textSlide = Tween<double>(begin: 12, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.38, curve: Curves.easeOutCubic),
      ),
    );
    _overlayOpacity = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.68, 1.0, curve: Curves.easeOutCubic),
      ),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _dismissed = true);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _revealAfterLogoReady();
  }

  Future<void> _revealAfterLogoReady() async {
    try {
      await precacheImage(_logoAsset, context);
    } catch (_) {
      // 预加载失败时继续正常显示，避免阻断进入主界面。
    }
    if (!mounted) return;
    // 等 Flutter 将已解码的 Logo 绘制到屏幕后再移除原生启动页，实现零闪烁衔接。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FlutterNativeSplash.remove();
      if (!mounted) return;
      _startTimer = Timer(const Duration(milliseconds: 90), () {
        if (mounted) _controller.forward();
      });
    });
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return widget.child;

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
              systemNavigationBarColor: AppTheme.backgroundColor,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
            child: IgnorePointer(
              ignoring: true,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Opacity(
                    opacity: _overlayOpacity.value,
                    child: child,
                  );
                },
                child: ColoredBox(
                  color: AppTheme.backgroundColor,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const logoSize = 144.0;
                      final textTop =
                          (constraints.maxHeight + logoSize) / 2 + 18;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          // Logo 严格保持在屏幕正中心，与原生系统开屏图标位置对齐，杜绝上跳。
                          const Center(
                            child: Image(
                              image: _logoAsset,
                              width: logoSize,
                              height: logoSize,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.medium,
                              gaplessPlayback: true,
                            ),
                          ),
                          Positioned(
                            left: 24,
                            right: 24,
                            top: textTop,
                            child: AnimatedBuilder(
                              animation: _controller,
                              builder: (context, child) {
                                return Opacity(
                                  opacity: _textOpacity.value,
                                  child: Transform.translate(
                                    offset: Offset(0, _textSlide.value),
                                    child: child,
                                  ),
                                );
                              },
                              child: const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '随礼记',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryColor,
                                      letterSpacing: 3.4,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    '人情往来 · 心意相传',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF7B6F67),
                                      letterSpacing: 2.2,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
