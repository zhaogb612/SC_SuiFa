/// 应用启动加载页。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么需要这一页
/// ═══════════════════════════════════════════════════════════════
///
/// 用户反馈：「点击应用后要在桌面等待 3 秒才进入，没有启动图」。
///
/// 原因是 main() 里有**两个平台通道 await 在 runApp 之前**：
///
///   1. SharedPreferences.getInstance()  读 XML，平台通道往返
///   2. getApplicationDocumentsDirectory()  又一次平台通道往返
///
/// 低端机上这两个合计 1–3 秒。这期间：
/// · Android 已经撤掉原生启动图（进程已启动）
/// · Flutter 还没画出第一帧
/// → 屏幕上什么都没有，用户以为卡死了。
///
/// ═══════════════════════════════════════════════════════════════
///  解决思路
/// ═══════════════════════════════════════════════════════════════
///
/// 改成**先 runApp，再初始化**：
///
///   1. 立即画出这一页（纯 Flutter，无需任何平台通道）
///   2. 后台异步加载依赖
///   3. 加载完成后切换到真正的应用
///
/// 视觉上与原生启动图完全一致（同底色、同图标、同位置），
/// 用户感觉是「启动图停留了一会儿然后进入应用」，
/// 而不是「黑屏 3 秒」。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../shared/widgets/app_icon.dart';

/// 启动加载页。
class SplashPage extends StatefulWidget {
  /// 创建页面。
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 与原生启动图同色，切换时没有色差
    const bg = Color(0xFFFBFBFD);

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 应用图标（与桌面图标同一份 SVG 语义）
            const AppIcon(AppIcons.cake, size: 72, color: Color(0xFF0F1A2E)),
            const SizedBox(height: AppSpacing.xl),

            // 应用名
            Text(
              '岁笺',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0F1A2E),
                letterSpacing: 4,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // 副标题
            Text(
              '记录重要的日子',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF8A94A6),
                letterSpacing: 1,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),

            // 加载指示：细线，克制
            FadeTransition(
              opacity: Tween<double>(begin: 0.25, end: 1.0).animate(
                CurvedAnimation(
                  parent: _controller,
                  curve: Curves.easeInOut,
                ),
              ),
              child: const SizedBox(
                width: 20,
                height: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFF2F6BFF),
                    borderRadius: BorderRadius.all(Radius.circular(1)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
