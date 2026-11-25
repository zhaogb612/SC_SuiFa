/// 添加人物：搜索与手动录入。
///
/// 两条路径：
/// 1. **搜索**：先查本地约 600 条数据集，本地无结果时自动走线上
/// 2. **手动录入**：用于数据集未收录的角色，或现实联系人
///
/// 设计依据 `docs/01-产品需求.md` 的场景 A 与 B。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/remote_character_service.dart';
import '../../domain/models/person.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/app_widgets.dart';
import 'home_providers.dart';
import 'person_edit_page.dart';

/// 添加人物页。
class AddPersonPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const AddPersonPage({super.key});

  @override
  ConsumerState<AddPersonPage> createState() => _AddPersonPageState();
}

class _AddPersonPageState extends ConsumerState<AddPersonPage> {
  final _controller = TextEditingController();
  /// 输入框的即时内容（每次按键都更新）。
  String _input = '';

  /// 实际用于搜索的关键词（防抖后更新）。
  String _keyword = '';

  /// 防抖计时器。
  Timer? _debounce;

  /// 正在加载详情的结果 id（用于显示 loading）。
  String? _loadingDetailId;

  /// 输入变化：防抖 400ms 后才真正发起搜索。
  ///
  /// 为什么需要防抖：每输入一个字符就查一次的话，
  /// 输「灰原哀」会发 3 次请求（灰、灰原、灰原哀），
  /// 三次并发竞争，反而比查一次更慢，
  /// 而且会撞上 API 限流。
  void _onInputChanged(String value) {
    setState(() => _input = value);

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() => _keyword = value.trim());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final asyncOutcome = ref.watch(characterSearchProvider(_keyword));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('添加'),
      ),
      body: Column(
        children: [
          _buildSearchField(),
          Expanded(
            child: _keyword.trim().isEmpty
                ? _buildIdle()
                : asyncOutcome.when(
                    data: (outcome) => _buildResults(outcome),
                    loading: () => const LoadingState(message: '搜索中'),
                    error: (e, _) => ErrorState(
                      message: '搜索失败',
                      onRetry: () => ref.invalidate(characterSearchProvider),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: TextField(
        controller: _controller,
        autofocus: true,
        style: AppTextStyles.body,
        decoration: InputDecoration(
          hintText: '角色名，支持中文 / 拼音 / 日文 / 英文',
          prefixIcon: const Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.sm,
            ),
            child: AppIcon(AppIcons.search, size: 18),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 0,
            minHeight: 0,
          ),
          suffixIcon: _keyword.isEmpty
              ? null
              : IconButton(
                  icon: const AppIcon(AppIcons.plus, size: 16),
                  tooltip: '清除',
                  onPressed: () {
                    _controller.clear();
                    _debounce?.cancel();
        setState(() {
          _input = '';
          _keyword = '';
        });
                  },
                ),
        ),
        onChanged: (value) => setState(() => _keyword = value),
      ),
    );
  }

  /// 未输入时的引导。
  Widget _buildIdle() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text('试试搜索', style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final kw in ['雷姆', 'leimu', 'Rem', '三笠', '初音'])
              _SuggestChip(
                label: kw,
                onTap: () {
                  _controller.text = kw;
                  _debounce?.cancel();
        setState(() {
          _input = kw;
          _keyword = kw;
        });
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        OutlinedButton.icon(
          onPressed: () => _openManualEntry(),
          icon: const AppIcon(AppIcons.edit, size: 16),
          label: const Text('手动录入一个人'),
        ),
      ],
    );
  }

  Widget _buildResults(SearchOutcome outcome) {
    if (outcome.state == SearchState.idle) {
      return const SizedBox.shrink();
    }

    if (outcome.isEmpty) {
      return ListView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        children: [
          const SizedBox(height: AppSpacing.lg),
          Text('没有找到「$_keyword」', style: AppTextStyles.bodyStrong),
          const SizedBox(height: AppSpacing.xs),
          Text(
            // 优先显示 notice（说明角色存在但缺生日这类情况），
            // 其次才是 error，最后给通用文案
            outcome.remoteNotice ??
                outcome.remoteError ??
                '本地与线上都没有收录这个角色。',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            onPressed: () => _openManualEntry(name: _keyword),
            icon: const AppIcon(AppIcons.edit, size: 16),
            label: const Text('手动录入生日'),
          ),
        ],
      );
    }

    // ── 统一展示合并结果 ──────────────────────────────────────
    //
    // 之前本地有结果就直接展示、不再显示线上结果，
    // 导致「双重模式」退化成只剩本地。现在合并展示，
    // 并在列表里用小标签标明每条来自哪里。
    final items = outcome.all;

    // 顶部说明：告诉用户线上查了吗、结果来自哪个库
    String? notice;
    if (outcome.state == SearchState.remoteOnly) {
      notice = '本地未收录，以下来自在线数据库';
    } else if (outcome.state == SearchState.both) {
      final sourceName = switch (outcome.remoteSource) {
        RemoteSource.bangumi => 'Bangumi',
        RemoteSource.anilist => 'AniList',
        _ => '在线数据库',
      };
      notice = '本地 ${outcome.local.length} 条 · '
          '另从 $sourceName 补充 ${outcome.remote.length} 条';
    }

    return ListView.builder(
      itemCount: items.length + (notice == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (notice != null && index == 0) {
          return _buildNotice(notice);
        }
        final i = notice == null ? index : index - 1;
        final item = items[i];
        // 判断是否来自线上（不在本地列表里就是线上）
        final isRemote = i >= outcome.local.length;
        return _ResultTile(
          item: item,
          isRemote: isRemote,
          isLoading: _loadingDetailId == item.id,
          onTap: () => _addFromDataset(item),
        );
      },
    );
  }

  Widget _buildNotice(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          AppIcon(
            AppIcons.search,
            size: 13,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<CharacterRecordView> items, String? notice) {
    return ListView.builder(
      itemCount: items.length + (notice == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (notice != null && index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                AppIcon(
                  AppIcons.search,
                  size: 13,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  notice,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          );
        }

        final item = items[index - (notice == null ? 0 : 1)];
        return _ResultTile(
          item: item,
          onTap: () => _addFromDataset(item),
        );
      },
    );
  }

  Future<void> _addFromDataset(CharacterRecordView item) async {
    // ── 若生日未加载，先取详情 ────────────────────────────────
    //
    // 搜索结果为了速度只带了名字，month/day 为 0。
    // 加入生日簿前必须补全，否则会存进一个「0 月 0 日」的坏数据。
    var record = item;

    if (record.month == 0 || record.day == 0) {
      if (!mounted) return;
      setState(() => _loadingDetailId = item.id);

      final service = ref.read(remoteCharacterServiceProvider);
      final full = await service.loadDetail(item.id);

      if (!mounted) return;
      setState(() => _loadingDetailId = null);

      if (full == null || full.month == 0) {
        // 没有生日 → 明确告知，而不是静默失败
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('数据源没有 TA 的生日'),
            content: Text(
              '「${item.name}」在 Bangumi 和 AniList 里都没有生日记录。\n\n'
              '这不是应用的问题——很多角色本来就没有官方生日设定'
              '（灰原哀、绫波丽都属于这类）。\n\n'
              '如果你知道 TA 的生日，可以手动录入。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('知道了'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _openManualEntry(name: item.name);
                },
                child: const Text('手动录入'),
              ),
            ],
          ),
        );
        return;
      }

      record = CharacterRecordView.fromRecord(full);
    }

    // ── 最终防御：生日必须合法 ────────────────────────────────
    //
    // 即使前面所有补全逻辑都失败，也绝不能把 0 月 0 日存进数据库。
    // 这是「坏数据流入」的最后一道闸门。
    if (!Person.isValidDate(record.month, record.day)) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('生日数据无效'),
          content: Text(
            '「」的生日信息不完整'
            '（ 月  日），'
            '无法计算倒计时。\n\n'
            '请手动录入生日。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _openManualEntry(name: record.name);
              },
              child: const Text('手动录入'),
            ),
          ],
        ),
      );
      return;
    }

    final repo = ref.read(personRepositoryProvider);
    final now = DateTime.now();

    await repo.create(
      Person(
        id: 0,
        kind: PersonKind.anime,
        displayName: record.name,
        originalName: record.originalName,
        aliases: record.aliases,
        avatarUrl: record.avatar,
        source: PersonSource.manual,
        sourceId: record.id,
        birthMonth: record.month,
        birthDay: record.day,
        createdAt: now,
        updatedAt: now,
      ),
    );

    // 新人物默认带 2 条提醒规则，必须重排才生效
    await ref.read(reminderServiceProvider).reschedule();

    if (!mounted) return;
    Navigator.of(context).pop();

    AppToast.show(context, '已添加「${record.name}」');
  }

  Future<void> _openManualEntry({String? name}) async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PersonEditPage(
          initialName: name,
          isManualEntry: true,
        ),
      ),
    );

    if (added == true && mounted) {
      Navigator.of(context).pop();
    }
  }
}

/// 建议搜索词。
class _SuggestChip extends StatelessWidget {
  const _SuggestChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceSunken,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// 搜索结果行。
class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.item,
    required this.onTap,
    this.isRemote = false,
    this.isLoading = false,
  });

  final CharacterRecordView item;
  final VoidCallback onTap;

  /// 是否来自线上数据库。
  final bool isRemote;

  /// 是否正在加载详情。
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              AppAvatar(
                name: item.name,
                size: 40,
                imageUrl: item.avatar,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.name,
                            style: AppTextStyles.bodyStrong,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isRemote) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSunken,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              '在线',
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (item.month == 0) ...[
                      const SizedBox(height: 1),
                      Text(
                        // 「待加载」会让人以为等一下就有，
                        // 但如果数据源本来就没记录，会一直等不到。
                        // 用「源无记录」更准确。
                        '数据源无生日记录',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textDisabled,
                        ),
                      ),
                    ] else if (item.originalName != null &&
                        item.originalName != item.name) ...[
                      const SizedBox(height: 1),
                      Text(
                        item.originalName!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textTertiary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                item.birthdayLabel,
                style: AppTextStyles.numberSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
