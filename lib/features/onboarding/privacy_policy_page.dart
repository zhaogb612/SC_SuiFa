/// 隐私政策页（双版本）。
///
/// 默认展示「简明版」，可切换到「完整版」九章条款。
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_icon.dart';
import 'privacy_content.dart';

/// 隐私政策页。
class PrivacyPolicyPage extends StatefulWidget {
  /// 创建页面。
  const PrivacyPolicyPage({
    super.key,
    this.showAgreeButton = false,
    this.onAgree,
    this.onDecline,
  });

  /// 是否显示「同意 / 不同意」按钮（首次启动时用）。
  final bool showAgreeButton;

  /// 同意回调。
  final VoidCallback? onAgree;

  /// 不同意回调。
  final VoidCallback? onDecline;

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  /// false = 简明版，true = 完整版。
  bool _showFull = false;

  final _scrollController = ScrollController();

  /// 是否已滚动到底部（仅首次启动流程需要）。
  bool _scrolledToBottom = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        if (_scrollController.position.maxScrollExtent <= 0) {
          setState(() => _scrolledToBottom = true);
        }
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 24 && !_scrolledToBottom) {
      setState(() => _scrolledToBottom = true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        leading: widget.showAgreeButton
            ? null
            : AppIconButton(
                assetPath: AppIcons.arrowLeft,
                semanticLabel: '返回',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
        title: const Text('隐私政策'),
        actions: [
          // 版本切换
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: TextButton(
              onPressed: () {
                final palette = AppPalette.of(context);
                setState(() {
                  _showFull = !_showFull;
                  _scrolledToBottom = false;
                });
                if (_scrollController.hasClients) {
                  _scrollController.jumpTo(0);
                }
              },
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _showFull ? '简明版' : '完整条款',
                style: AppTextStyles.caption.copyWith(
                  color: palette.primary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_showFull) _buildBriefHeader(palette),
          Expanded(
            child: _showFull
                ? _buildFullPolicy(palette)
                : _buildBriefPolicy(palette),
          ),
          if (widget.showAgreeButton) _buildAgreeBar(palette),
        ],
      ),
    );
  }

  Widget _buildBriefHeader(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          AppIcon(
            AppIcons.shield,
            size: 15,
            color: palette.primary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '以下是最关键的内容。想了解完整条款请点右上角。',
              style: AppTextStyles.label.copyWith(
                color: palette.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 简明版。
  Widget _buildBriefPolicy(AppPalette palette) {
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < kBriefPoints.length; i++) ...[
            _BriefCard(
              index: i + 1,
              point: kBriefPoints[i],
              palette: palette,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              '以上是简明说明，不构成完整条款\n'
              '更新于 $kPolicyUpdatedAt',
              style: AppTextStyles.label.copyWith(
                color: palette.textTertiary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  /// 完整版（九章）。
  Widget _buildFullPolicy(AppPalette palette) {
    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        // 元信息
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: palette.surfaceSunken,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '版本 $kPolicyVersion',
                style: AppTextStyles.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '更新日期：$kPolicyUpdatedAt',
                style: AppTextStyles.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              Text(
                '生效日期：$kPolicyEffectiveAt',
                style: AppTextStyles.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),

        // 九章正文
        for (final section in kFullPolicy) ...[
          _PolicySectionView(section: section, palette: palette),
          const SizedBox(height: AppSpacing.xl),
        ],
      ],
    );
  }

  Widget _buildAgreeBar(AppPalette palette) {
    return Container(
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _scrolledToBottom ? widget.onAgree : null,
              child: Text(
                _scrolledToBottom ? '同意并继续' : '请向下滑动阅读',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: widget.onDecline,
              child: Text(
                '不同意',
                style: AppTextStyles.body.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 简明版的一张卡片。
class _BriefCard extends StatelessWidget {
  const _BriefCard({
    required this.index,
    required this.point,
    required this.palette,
  });

  final int index;
  final BriefPoint point;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 序号
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: palette.primarySoft,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            child: Text(
              '$index',
              style: AppTextStyles.label.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                point.title,
                style: AppTextStyles.bodyStrong.copyWith(
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                point.body,
                style: AppTextStyles.body.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 完整版的一章。
class _PolicySectionView extends StatelessWidget {
  const _PolicySectionView({required this.section, required this.palette});

  final PolicySection section;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              section.number,
              style: AppTextStyles.h3.copyWith(color: palette.primary),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                section.title,
                style: AppTextStyles.h3.copyWith(color: palette.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final p in section.paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _buildParagraph(p),
          ),
      ],
    );
  }

  /// 渲染段落，支持 `**加粗**` 标记。
  ///
  /// 自己实现而不引第三方 Markdown 包，是因为只需要这一种标记，
  /// 引入整个 Markdown 渲染器不值得。
  Widget _buildParagraph(String text) {
    final palette = this.palette;
    final spans = <TextSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*');
    var last = 0;

    for (final m in pattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      spans.add(
        TextSpan(
          text: m.group(1),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      );
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }

    return Text.rich(
      TextSpan(
        style: AppTextStyles.body.copyWith(color: palette.textSecondary),
        children: spans,
      ),
    );
  }
}
