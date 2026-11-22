/// 日记首页。
///
/// ═══════════════════════════════════════════════════════════════
///  设计参考
/// ═══════════════════════════════════════════════════════════════
///
/// 参考用户提供的笔记应用截图，关键特征：
///
/// · **顶部大标题 + 条目计数**（不是普通 AppBar 标题）
/// · **搜索框常驻**（而不是藏在右上角图标里）
/// · **按时间分组**（今天 / 昨天 / 更早），带日期小标题
/// · **卡片式条目**，浅色底、圆角、无边框
/// · 每条显示：标题 + 首行摘要 + 日期
/// · **右上角更多菜单**（视图切换、批量删除、排序）
/// · 底部 FAB 写新日记
///
/// 与之前的区别：之前是扁平分隔线列表，信息密度低，
/// 扫一眼看不出「哪天写了几篇」。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/diary_entry.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'diary_editor_page.dart';
import 'diary_providers.dart';
import 'encrypted_diary_page.dart';

/// 日记首页。
class DiaryPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const DiaryPage({super.key});

  @override
  ConsumerState<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends ConsumerState<DiaryPage> {
  /// 搜索关键词。
  String _query = '';

  /// 排序：true = 最新在前。
  bool _newestFirst = true;

  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final asyncEntries = ref.watch(diaryListProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(asyncEntries.asData?.value.length ?? 0),
            _buildSearchBar(),
            Expanded(
              child: asyncEntries.when(
                data: (entries) => _buildBody(entries),
                loading: () => const LoadingState(),
                error: (e, _) => ErrorState(
                  message: '读取日记失败',
                  onRetry: () => ref.invalidate(diaryListProvider),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _buildFab(),
    );
  }

  // ── 顶部 ────────────────────────────────────────────────────

  Widget _buildHeader(int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('日记', style: AppTextStyles.h1),
                    const SizedBox(width: AppSpacing.sm),
                    // 条目计数，参考截图的「93 条笔记」
                    if (total > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '$total 篇',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _todayLabel(),
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          // 加密日记入口
          AppIconButton(
            assetPath: AppIcons.lock,
            semanticLabel: '加密日记',
            color: AppColors.textSecondary,
            onPressed: _openEncrypted,
          ),
          // 更多菜单
          _buildMoreMenu(),
        ],
      ),
    );
  }

  Widget _buildMoreMenu() {
    return PopupMenuButton<String>(
      icon: AppIcon(
        AppIcons.settings,
        size: 20,
        color: AppColors.textSecondary,
        semanticLabel: '更多',
      ),
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.hairline),
      ),
      onSelected: (value) {
        switch (value) {
          case 'sort':
            setState(() => _newestFirst = !_newestFirst);
          case 'encrypted':
            _openEncrypted();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'sort',
          child: Text(
            _newestFirst ? '排序：最新在前' : '排序：最早在前',
            style: AppTextStyles.body,
          ),
        ),
        PopupMenuItem(
          value: 'encrypted',
          child: Text('加密日记', style: AppTextStyles.body),
        ),
      ],
    );
  }

  static String _todayLabel() {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final now = DateTime.now();
    return '${now.year} 年 ${now.month} 月 ${now.day} 日 · '
        '周${weekdays[now.weekday - 1]}';
  }

  // ── 搜索 ────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: TextField(
        controller: _searchController,
        style: AppTextStyles.body,
        onChanged: (v) => setState(() => _query = v.trim()),
        decoration: InputDecoration(
          hintText: '搜索日记',
          prefixIcon: Padding(
            padding: EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
            child: AppIcon(
              AppIcons.search,
              size: 16,
              color: AppColors.textTertiary,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: AppIcon(
                    AppIcons.plus,
                    size: 14,
                    color: AppColors.textTertiary,
                    semanticLabel: '清除',
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          fillColor: AppColors.surfaceSunken,
        ),
      ),
    );
  }

  // ── 列表 ────────────────────────────────────────────────────

  Widget _buildBody(List<DiaryEntry> allEntries) {
    // 过滤
    var entries = allEntries;
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      entries = entries.where((e) {
        return e.content.toLowerCase().contains(q) ||
            (e.title?.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    // 排序
    entries = [...entries]..sort((a, b) => _newestFirst
        ? b.entryDate.compareTo(a.entryDate)
        : a.entryDate.compareTo(b.entryDate));

    if (entries.isEmpty) {
      return EmptyState(
        iconPath: AppIcons.notebook,
        title: _query.isEmpty ? '还没有日记' : '没有匹配的日记',
        description: _query.isEmpty ? '记录今天发生了什么吧' : '换个关键词试试',
        actionLabel: _query.isEmpty ? '写一篇' : null,
        onAction: _query.isEmpty ? _openEditor : null,
      );
    }

    // 按日期分组
    final groups = <String, List<DiaryEntry>>{};
    for (final e in entries) {
      final key = _groupKey(e.entryDate);
      groups.putIfAbsent(key, () => []).add(e);
    }

    final groupOrder = groups.keys.toList();

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.huge),
      itemCount: groupOrder.length,
      itemBuilder: (context, index) {
        final key = groupOrder[index];
        final items = groups[key]!;
        return _buildGroup(key, items);
      },
    );
  }

  Widget _buildGroup(String title, List<DiaryEntry> entries) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Text(
                title,
                style: AppTextStyles.overline.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '${entries.length}',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textDisabled,
                ),
              ),
            ],
          ),
        ),
        for (final entry in entries)
          _DiaryCard(
            entry: entry,
            onTap: () => _openEditor(entry: entry),
          ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  /// 分组标题。
  ///
  /// 「今天」「昨天」之后用「M 月 D 日」，
  /// 超过一年的用「YYYY 年 M 月」。
  static String _groupKey(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff < 7) return '$diff 天前';
    if (date.year == now.year) {
      return DateFormat('M 月 d 日').format(date);
    }
    return DateFormat('yyyy 年 M 月').format(date);
  }

  // ── 操作 ────────────────────────────────────────────────────

  Future<void> _openEditor({DiaryEntry? entry}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DiaryEditorPage(entry: entry, encrypted: false),
      ),
    );
  }

  void _openEncrypted() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const EncryptedDiaryPage()),
    );
  }

  Widget _buildFab() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        elevation: 0,
        child: InkWell(
          onTap: _openEditor,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: AppIcon(
                AppIcons.plus,
                size: 22,
                color: AppColors.onAccent,
                semanticLabel: '写日记',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单篇日记卡片。
///
/// 设计要点：
/// · 左侧大号日期数字，成为视觉重心（参考截图）
/// · 右侧标题 + 摘要
/// · 卡片浅色底、圆角、无边框
class _DiaryCard extends StatelessWidget {
  const _DiaryCard({required this.entry, required this.onTap});

  final DiaryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final isToday = _isToday(entry.entryDate);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xxs,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 左侧日期
                _buildDateBlock(isToday),
                const SizedBox(width: AppSpacing.md),
                // 右侧内容
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.displayTitle,
                              style: AppTextStyles.bodyStrong,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (entry.mood != null) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                entry.mood!.label,
                                style: AppTextStyles.label.copyWith(
                                  color: AppColors.primary,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (entry.preview.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          entry.preview,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        _timeLabel(entry.entryDate),
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 左侧圆形日期头像。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  为什么是圆形
  /// ═══════════════════════════════════════════════════════
  ///
  /// 参考用户提供的笔记应用截图：左侧是一个**实心圆**，
  /// 圆形里是日期数字。
  ///
  /// 相比之前的「大号日 + 小号月」两行文字：
  /// · 圆形边界形成明确的视觉锚点，列表扫读更快
  /// · 与头像/图标体系同构（AppAvatar 也是圆形），
  ///   小白用户一眼就知道「这代表一条记录」
  /// · 今天是品牌色实心圆，一眼能认出
  Widget _buildDateBlock(bool isToday) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isToday ? AppColors.primary : AppColors.surfaceSunken,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${entry.entryDate.day}',
            style: AppTextStyles.number.copyWith(
              fontSize: 17,
              height: 1.0,
              color: isToday ? AppColors.white : AppColors.ink,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            '${entry.entryDate.month} 月',
            style: AppTextStyles.label.copyWith(
              color: isToday
                  ? AppColors.white.withValues(alpha: 0.85)
                  : AppColors.textTertiary,
              fontSize: 9,
              height: 1.0,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }

  static bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  static String _timeLabel(DateTime date) {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '周${weekdays[date.weekday - 1]} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}
