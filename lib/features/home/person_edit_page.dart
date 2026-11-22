/// 新增 / 编辑人物。
///
/// 同一个页面兼顾两种场景：
/// - **手动录入**（`isManualEntry = true`）：新建一个人物
/// - **编辑已有**（`personId != null`）：修改已有记录
///
/// 设计依据 `docs/01-产品需求.md` 的场景 B。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/birthday_calculator.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/person.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'home_providers.dart';

/// 人物编辑页。
class PersonEditPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const PersonEditPage({
    super.key,
    this.personId,
    this.initialName,
    this.isManualEntry = false,
  });

  /// 要编辑的人物 ID。为 null 表示新建。
  final int? personId;

  /// 初始名称（从搜索页带入）。
  final String? initialName;

  /// 是否为手动录入模式。
  final bool isManualEntry;

  @override
  ConsumerState<PersonEditPage> createState() => _PersonEditPageState();
}

class _PersonEditPageState extends ConsumerState<PersonEditPage> {
  final _nameController = TextEditingController();
  final _originalNameController = TextEditingController();
  final _noteController = TextEditingController();

  int _month = 1;
  int _day = 1;
  int? _year;
  bool _isAnime = false;
  bool _loading = true;
  Person? _existing;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.initialName ?? '';
    _isAnime = !widget.isManualEntry;
    _load();
  }

  Future<void> _load() async {
    if (widget.personId == null) {
      setState(() => _loading = false);
      return;
    }

    final repo = ref.read(personRepositoryProvider);
    final person = await repo.findById(widget.personId!);

    if (!mounted) return;
    setState(() {
      _existing = person;
      if (person != null) {
        _nameController.text = person.displayName;
        _originalNameController.text = person.originalName ?? '';
        _noteController.text = person.note ?? '';
        _month = person.birthMonth;
        _day = person.birthDay;
        _year = person.birthYear;
        _isAnime = person.kind == PersonKind.anime;
      }
      _loading = false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _originalNameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// 当月的最大天数（2 月按 29 天算，允许录入 2/29 生日）。
  int get _maxDay {
    const days = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return days[_month - 1];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const LoadingState(),
      );
    }

    final isEditing = widget.personId != null;

    return Scaffold(
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(isEditing ? '编辑' : '手动录入'),
        actions: [
          if (isEditing)
            AppIconButton(
              assetPath: AppIcons.trash,
              semanticLabel: '删除',
              color: AppColors.danger,
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _buildTypeSelector(),
          const SizedBox(height: AppSpacing.xl),
          _buildNameField(),
          const SizedBox(height: AppSpacing.lg),
          _buildBirthdayPicker(),
          const SizedBox(height: AppSpacing.lg),
          _buildNoteField(),
          const SizedBox(height: AppSpacing.xxl),
          ElevatedButton(
            onPressed: _save,
            child: Text(isEditing ? '保存' : '添加'),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Widget _buildTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('类型', style: AppTextStyles.caption),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _TypeChip(
                label: '动漫角色',
                selected: _isAnime,
                onTap: () => setState(() => _isAnime = true),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _TypeChip(
                label: '身边的人',
                selected: !_isAnime,
                onTap: () => setState(() => _isAnime = false),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNameField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('名字', style: AppTextStyles.caption),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _nameController,
          style: AppTextStyles.body,
          decoration: const InputDecoration(hintText: '必填'),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _originalNameController,
          style: AppTextStyles.body,
          decoration: const InputDecoration(
            hintText: '原名（可选，如 レム / Rem）',
          ),
          textInputAction: TextInputAction.next,
        ),
      ],
    );
  }

  Widget _buildBirthdayPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('生日', style: AppTextStyles.caption),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _NumberDropdown(
                label: '月',
                value: _month,
                max: 12,
                onChanged: (v) {
                  setState(() {
                    _month = v;
                    // 切换月份后修正日期，避免出现 4/31
                    if (_day > _maxDay) _day = _maxDay;
                  });
                },
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _NumberDropdown(
                label: '日',
                value: _day,
                max: _maxDay,
                onChanged: (v) => setState(() => _day = v),
              ),
            ),
          ],
        ),
        if (_month == 2 && _day == 29) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '2 月 29 日在平年会按 2 月 28 日提醒',
            style: AppTextStyles.label.copyWith(color: AppColors.primary),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        _buildYearPicker(),
      ],
    );
  }

  /// 出生年份（可选）。
  ///
  /// 为什么可选：
  /// · 动漫角色的出生年份多为虚构（如 Spike 是 2044 年），
  ///   如实填写会算出荒谬的年龄
  /// · 很多角色根本没有设定年份
  ///
  /// 填了才显示年龄；不填只显示星座。
  Widget _buildYearPicker() {
    final thisYear = DateTime.now().year;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('出生年份', style: AppTextStyles.caption),
            const SizedBox(width: AppSpacing.xs),
            Text(
              '可选',
              style: AppTextStyles.label.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<int?>(
          initialValue: _year,
          decoration: const InputDecoration(labelText: '年'),
          style: AppTextStyles.body,
          isExpanded: true,
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('不填（只记生日，不算年龄）'),
            ),
            for (var y = thisYear; y >= thisYear - 120; y--)
              DropdownMenuItem<int?>(
                value: y,
                child: Text('$y 年'),
              ),
          ],
          onChanged: (v) => setState(() => _year = v),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _year == null
              ? '填写后会显示「将满 N 岁」。动漫角色的年份多为虚构，不填也可以。'
              : _ageHint(),
          style: AppTextStyles.label.copyWith(
            color: _year == null
                ? AppColors.textTertiary
                : AppColors.primary,
          ),
        ),
      ],
    );
  }

  /// 年龄提示。
  String _ageHint() {
    final age = BirthdayCalculator.ageAtNextBirthday(
      birthYear: _year,
      birthMonth: _month,
      birthDay: _day,
    );
    if (age == null) return '';
    if (age < 0) return '算出的年龄为 $age 岁，年份可能填错了';
    if (age > 150) return '算出的年龄为 $age 岁，年份可能填错了';
    return '下次生日将满 $age 岁';
  }

  Widget _buildNoteField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('备注', style: AppTextStyles.caption),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _noteController,
          style: AppTextStyles.body,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: '可选，比如喜欢的作品、送礼灵感',
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请填写名字')),
      );
      return;
    }

    final repo = ref.read(personRepositoryProvider);
    final now = DateTime.now();
    final originalName = _originalNameController.text.trim();
    final note = _noteController.text.trim();

    if (_existing != null) {
      await repo.update(
        _existing!.copyWith(
          displayName: name,
          originalName: originalName.isEmpty ? null : originalName,
          note: note.isEmpty ? null : note,
          birthMonth: _month,
          birthDay: _day,
          birthYear: _year,
          kind: _isAnime ? PersonKind.anime : PersonKind.real,
          updatedAt: now,
        ),
      );
    } else {
      await repo.create(
        Person(
          id: 0,
          kind: _isAnime ? PersonKind.anime : PersonKind.real,
          displayName: name,
          originalName: originalName.isEmpty ? null : originalName,
          note: note.isEmpty ? null : note,
          birthMonth: _month,
          birthDay: _day,
          birthYear: _year,
          source: PersonSource.manual,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这个人？'),
        content: Text(
          '「${_existing?.displayName ?? ''}」及其提醒规则会被一并删除，无法恢复。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await ref.read(personRepositoryProvider).delete(widget.personId!);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }
}

/// 类型选择 chip。
class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: AppTextStyles.body.copyWith(
              color: selected ? AppColors.primary : AppColors.textPrimary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// 数字下拉选择器。
class _NumberDropdown extends StatelessWidget {
  const _NumberDropdown({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      style: AppTextStyles.body,
      items: [
        for (var i = 1; i <= max; i++)
          DropdownMenuItem(value: i, child: Text('$i')),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
