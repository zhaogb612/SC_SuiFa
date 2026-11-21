/// 添加人物：搜索与手动录入。
///
/// 提供两条路径：
/// 1. **搜索内置数据集**（中文名 / 日文名 / 罗马音 / 拼音均可）
/// 2. **手动录入**（用于数据集里没有的角色，或现实联系人）
///
/// 设计依据 `docs/01-产品需求.md` 的场景 A 与 B。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/character_dataset.dart';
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
    final results = ref.watch(characterSearchProvider(_keyword));

    return Scaffold(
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
                ? _buildEmptyHint(context)
                : _buildResults(context, results),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: TextField(
        controller: _controller,
        autofocus: true,
        style: AppTextStyles.body,
        decoration: const InputDecoration(
          hintText: '输入角色名，支持中文 / 拼音 / 日文 / 英文',
          prefixIcon: Padding(
            padding: EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.sm),
            child: AppIcon(AppIcons.search, size: 20),
          ),
          prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
        ),
        onChanged: (value) => setState(() => _keyword = value),
      ),
    );
  }

  Widget _buildEmptyHint(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: AppSpacing.xl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(
            '可以试试：雷姆、leimu、lm、Rem、レム',
            style: AppTextStyles.caption,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: OutlinedButton.icon(
            onPressed: () => _openManualEntry(context),
            icon: const AppIcon(AppIcons.edit, size: 18),
            label: const Text('手动录入一个人'),
          ),
        ),
      ],
    );
  }

  Widget _buildResults(BuildContext context, List<CharacterRecordView> results) {
    if (results.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('没有找到「$_keyword」', style: AppTextStyles.body),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '内置数据集可能未收录这个角色，你可以手动录入生日。',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton.icon(
                  onPressed: () => _openManualEntry(context, name: _keyword),
                  icon: const AppIcon(AppIcons.edit, size: 18),
                  label: const Text('手动录入'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      itemCount: results.length,
      separatorBuilder: (_, __) => const Divider(indent: AppSpacing.lg),
      itemBuilder: (context, index) {
        final item = results[index];
        return _ResultTile(
          item: item,
          onTap: () => _addFromDataset(context, item),
        );
      },
    );
  }

  /// 从数据集添加：直接创建，使用默认提醒规则。
  Future<void> _addFromDataset(
    BuildContext context,
    CharacterRecordView item,
  ) async {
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

    if (!context.mounted) return;
    Navigator.of(context).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已添加「${item.name}」')),
    );
  }

  /// 打开手动录入页。
  Future<void> _openManualEntry(BuildContext context, {String? name}) async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PersonEditPage(
          initialName: name,
          isManualEntry: true,
        ),
      ),
    );

    if (added == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }
}

/// 搜索结果行。
class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.item, required this.onTap});

  final CharacterRecordView item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      leading: AppAvatar(
        name: item.name,
        imageUrl: item.avatar,
      ),
      title: Text(item.name, style: AppTextStyles.bodyStrong),
      subtitle: item.originalName == null
          ? null
          : Text(item.originalName!, style: AppTextStyles.caption),
      trailing: Text(item.birthdayLabel, style: AppTextStyles.caption),
    );
  }
}
