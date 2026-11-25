/// 使用说明：分步教程。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么不写成一整页文字
/// ═══════════════════════════════════════════════════════════════
///
/// 用户要求：「教用户一步一步怎么做，像游戏那种基础教程」。
///
/// 一整页说明文字，用户不会读——这是常识。
/// 游戏教程之所以有效，是因为它：
///
/// · **一次只讲一件事**——当前屏幕只有一个焦点
/// · **有进度感**——「3 / 7」让人知道还剩多少
/// · **可跳过**——老用户不想被拖着走
/// · **有图示**——抽象步骤配具体图形
///
/// 所以这里做成分页卡片：
///   一页 = 一个步骤 = 一个动作
///   底部有进度点和「上一步 / 下一步」
///   右上角随时可以关掉
///
/// ═══════════════════════════════════════════════════════════════
///  步骤设计原则
/// ═══════════════════════════════════════════════════════════════
///
/// 每个步骤都必须是「用户真的要做的事」，
/// 不写「本应用具有以下功能」这种废话。
///
/// 顺序按用户实际会遇到的路径排：
///   先加人 → 再看到倒计时 → 再设提醒
///   → 写日记 → 记备忘 → 看日历 → 加密保护
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';

/// 一个教程步骤。
class _TutorialStep {
  const _TutorialStep({
    required this.icon,
    required this.title,
    required this.description,
    required this.tips,
  });

  /// 图形。
  final String icon;

  /// 这一步要做什么。
  final String title;

  /// 怎么做。
  final String description;

  /// 补充要点（可空）。
  final List<String> tips;
}

/// 使用说明页。
class TutorialPage extends StatefulWidget {
  /// 创建页面。
  const TutorialPage({super.key});

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  final _controller = PageController();
  int _index = 0;

  static const List<_TutorialStep> _steps = [
    _TutorialStep(
      icon: AppIcons.cake,
      title: '第一步：添加一个人',
      description:
          '点首页右下角的 + 号。\n\n'
          '可以搜动漫角色（内置 800 多个热门角色），'
          '也可以手动录入身边的人。',
      tips: [
        '搜不到的角色可以手动填生日',
        '有些角色官方没公布生日，这种情况只能手填',
      ],
    ),
    _TutorialStep(
      icon: AppIcons.bell,
      title: '第二步：看倒计时',
      description:
          '加完之后，首页会显示「还有几天过生日」。\n\n'
          '7 天内的会单独成一组，方便你提前准备。',
      tips: [
        '列表按「距离下次生日」自动排序',
        '当天过生日的人会在最上面用大卡片显示',
      ],
    ),
    _TutorialStep(
      icon: AppIcons.shield,
      title: '第三步：设置提醒',
      description:
          '点进某个人 → 找到「提醒」→ 修改时间。\n\n'
          '可以设成提前 1 天、3 天、7 天，'
          '也可以设成当天几点。',
      tips: [
        '第一次用请到「设置 → 权限与提醒」发一条测试通知',
        '若收不到，需要去系统设置里允许本应用后台运行',
      ],
    ),
    _TutorialStep(
      icon: AppIcons.notebook,
      title: '第四步：写日记',
      description:
          '切到「日记」标签，点 + 开始写。\n\n'
          '底部一排按钮：清单、样式、图片、录音、导入文件。\n'
          '字可以直接改样式，不用记任何语法。',
      tips: [
        '图片会自动压缩成 WebP，不占空间',
        '录音和文件会显示成可点击的卡片，不是一段文字',
      ],
    ),
    _TutorialStep(
      icon: AppIcons.close,
      title: '第五步：记备忘',
      description:
          '切到「备忘录」标签。\n\n'
          '写待办、勾选完成、置顶重要的条目，'
          '也可以给某条设一个提醒时间。',
      tips: [
        '有提醒的条目过期后会自动标红',
        '长按可以快速删除',
      ],
    ),
    _TutorialStep(
      icon: AppIcons.calendar,
      title: '第六步：看日历',
      description:
          '切到「日历」标签，按月查看谁要过生日。\n\n'
          '每格下方有农历，选中某天还能看到星座、'
          '节气和黄历宜忌。',
      tips: [
        '有生日的日子下方会有小圆点',
        '整页可以上下滑动，人多也不会看不全',
      ],
    ),
    _TutorialStep(
      icon: AppIcons.lock,
      title: '第七步：保护隐私',
      description:
          '「设置 → 备份与恢复」可以导出加密备份，'
          '换手机时导入即可。\n\n'
          '「日记」里有加密日记入口，'
          '需要密码才能打开。',
      tips: [
        '备份文件带密码加密，忘了密码打不开',
        '离开应用会自动锁上加密日记',
      ],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _index == _steps.length - 1;

  @override
  Widget build(BuildContext context) {
    // 订阅主题，深浅色切换后需重建
    AppColors.watch(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('使用说明', style: AppTextStyles.bodyStrong),
        actions: [
          // 随时可以跳过——老用户不想被拖着走
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(
              '跳过',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: Column(
        children: [
          // 顶部进度条：一眼看出还剩多少
          _buildProgressBar(),

          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _steps.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => _buildStep(_steps[i], i),
            ),
          ),

          _buildBottomBar(),
        ],
      ),
    );
  }

  /// 顶部细进度条。
  Widget _buildProgressBar() {
    final progress = (_index + 1) / _steps.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '第 ${_index + 1} 步',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '${_index + 1} / ${_steps.length}',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(1),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 2,
              backgroundColor: AppColors.hairline,
              valueColor: AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(_TutorialStep step, int index) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 图形
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Center(
              child: AppIcon(
                step.icon,
                size: 30,
                color: AppColors.primary,
                semanticLabel: step.title,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 标题
          Text(step.title, style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.md),

          // 步骤说明
          Text(
            step.description,
            style: AppTextStyles.body.copyWith(
              color: AppColors.textSecondary,
              height: 1.7,
            ),
          ),

          // 补充要点
          if (step.tips.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(
              '小提示',
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final tip in step.tips)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.textDisabled,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        tip,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textTertiary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// 底部导航。
  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              // 上一步
              if (_index > 0)
                TextButton(
                  onPressed: () => _controller.previousPage(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                  ),
                  child: Text(
                    '上一步',
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              const Spacer(),

              // 下一步 / 完成
              SizedBox(
                width: 120,
                child: ElevatedButton(
                  onPressed: () {
                    if (_isLast) {
                      Navigator.of(context).maybePop();
                      return;
                    }
                    _controller.nextPage(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                    );
                  },
                  child: Text(_isLast ? '开始使用' : '下一步'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
