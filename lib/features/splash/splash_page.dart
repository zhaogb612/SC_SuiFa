/// 应用启动页。
///
/// ═══════════════════════════════════════════════════════════════
///  设计要点
/// ═══════════════════════════════════════════════════════════════
///
/// 用户要求：
/// · 随主题变动（深色 / 浅色都要适配）
/// · 中间显示应用图标
/// · 图标是**不带背景的纯 SVG**，黑色
///
/// 这里用 [AppIcons.cake]——与桌面图标同一个蛋糕造型，
/// 单色线性 SVG，无任何底色方块。
/// 颜色跟随主题：浅色模式近黑，深色模式近白（否则看不见）。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么要先 runApp 再初始化
/// ═══════════════════════════════════════════════════════════════
///
/// 旧实现在 runApp 之前有两个平台通道 await：
///   SharedPreferences.getInstance()  与
///   getApplicationDocumentsDirectory()
///
/// 低端机上合计 1–3 秒。这期间：
/// · Android 已撤掉原生启动图（进程起来了）
/// · Flutter 还没画第一帧（还在等 await）
/// → 屏幕上什么都没有，用户以为卡死。
///
/// 本页是纯 Flutter 组件，不碰任何平台通道，几毫秒就能出帧。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../shared/widgets/app_icon.dart';

/// 启动页。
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
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ═══════════════════════════════════════════════════════
    //  跟随系统主题
    // ═══════════════════════════════════════════════════════
    //
    // 启动页在 ProviderScope 之外，读不到 AppColors 的同步值，
    // 所以直接用 MediaQuery 的平台亮度判断。
    //
    // 这也符合直觉：用户手机是深色模式，启动图就该是深色。
    final isDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;

    // 背景：与主题背景同色，避免进入应用时色差跳变
    final bg = isDark ? const Color(0xFF0D1117) : const Color(0xFFFBFBFD);

    // 图标颜色：浅色模式用近黑，深色模式用近白
    // （纯黑图标在深色背景上完全看不见）
    final fg = isDark ? const Color(0xFFE6EDF3) : const Color(0xFF0F1A2E);

    // 副标题与加载条用弱化色
    final muted = isDark ? const Color(0xFF7D8590) : const Color(0xFF8A94A6);
    final accent = isDark ? const Color(0xFF6E9BFF) : const Color(0xFF2F6BFF);

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ── 应用图标（纯 SVG，无背景）──────────────────
            //
            // 与桌面图标同一造型的蛋糕线稿。
            // AppIcon 内部用 SvgPicture 渲染，天然支持着色。
            AppIcon(
              AppIcons.cake,
              size: 76,
              color: fg,
              semanticLabel: '岁笺',
            ),

            const SizedBox(height: AppSpacing.xl),

            // ── 应用名 ────────────────────────────────────
            Text(
              '岁笺',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w600,
                color: fg,
                letterSpacing: 5,
                decoration: TextDecoration.none,
              ),
            ),

            const SizedBox(height: AppSpacing.xs),

            // ── 副标题 ────────────────────────────────────
            Text(
              '记录重要的日子',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: muted,
                letterSpacing: 1.5,
                decoration: TextDecoration.none,
              ),
            ),

            const SizedBox(height: AppSpacing.xxl),

            // ── 加载指示 ──────────────────────────────────
            //
            // 一条呼吸式细线，比转圈更克制，也不抢图标注意力。
            FadeTransition(
              opacity: Tween<double>(begin: 0.2, end: 1).animate(
                CurvedAnimation(
                  parent: _controller,
                  curve: Curves.easeInOut,
                ),
              ),
              child: Container(
                width: 24,
                height: 2,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
