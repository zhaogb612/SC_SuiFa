/// 添加人物：搜索与手动录入。
///
/// 两条路径：
/// 1. **搜索**：先查本地约 600 条数据集，本地无结果时自动走线上
/// 2. **手动录入**：用于数据集未收录的角色，或现实联系人
///
/// 设计依据 `docs/01-产品需求.md` 的场景 A 与 B。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/person.dart';
import '../../shared/widgets/app_icon.dart';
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
  String _keyword = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                    setState(() => _keyword = '');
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
                  setState(() => _keyword = kw);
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
            outcome.remoteError ?? '本地与线上都没有收录这个角色。',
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

    // 本地有结果：直接展示（不混入线上的，避免重复）
    if (outcome.local.isNotEmpty) {
      return _buildList(outcome.local, null);
    }

    // 线上结果：加一行说明，让用户知道这不是本地数据
    return _buildList(
      outcome.remote,
      '本地未收录，以下来自在线数据库',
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
    final repo = ref.read(personRepositoryProvider);
    final now = DateTime.now();

    await repo.create(
      Person(
        id: 0,
        kind: PersonKind.anime,
        displayName: item.name,
        originalName: item.originalName,
        aliases: item.aliases,
        avatarUrl: item.avatar,
        source: PersonSource.manual,
        sourceId: item.id,
        birthMonth: item.month,
        birthDay: item.day,
        createdAt: now,
        updatedAt: now,
      ),
    );

    if (!mounted) return;
    Navigator.of(context).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已添加「${item.name}」')),
    );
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
  const _ResultTile({required this.item, required this.onTap});

  final CharacterRecordView item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
                    Text(
                      item.name,
                      style: AppTextStyles.bodyStrong,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.originalName != null &&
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
