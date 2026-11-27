/// 新增 / 编辑人物。
///
/// 同一个页面兼顾两种场景：
/// - **手动录入**（`isManualEntry = true`）：新建一个人物
/// - **编辑已有**（`personId != null`）：修改已有记录
///
/// 设计依据 `docs/01-产品需求.md` 的场景 B。
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/birthday_calculator.dart';
import '../../core/providers.dart';
import '../../data/services/avatar_service.dart';
import '../../core/theme/app_text_styles.dart';
import '../../domain/models/person.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/birthday_wheel_picker.dart';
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

  /// 当前选中的头像路径（本地文件）。
  String? _avatarPath;

  /// 进入编辑页时的原始头像路径（用于判断是否需要清理旧文件）。
  String? _originalAvatarPath;

  /// 远程头像地址。设置本地头像后会清空。
  String? _avatarUrl;

  /// 是否正在处理（选图、保存等）。
  bool _busy = false;
  bool _isAnime = false;
  bool _loading = true;

  /// 是否正在保存（防重复提交）。
  bool _saving = false;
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
        _avatarPath = person.avatarPath;
        _originalAvatarPath = person.avatarPath;
        _avatarUrl = person.avatarUrl;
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
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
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
          _buildAvatarPicker(),
          const SizedBox(height: AppSpacing.lg),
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

  /// 头像选择。
  ///
  /// 支持相册选图、拍照、移除三种操作。
  /// 图片会复制到应用私有目录，数据库只存路径。
  Widget _buildAvatarPicker() {
    final hasAvatar = _avatarPath != null && _avatarPath!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('头像', style: AppTextStyles.caption),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            // 头像预览
            GestureDetector(
              onTap: _pickAvatar,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.surfaceSunken,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  image: hasAvatar
                      ? DecorationImage(
                          image: FileImage(File(_avatarPath!)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: hasAvatar
                    ? null
                    : Center(
                        child: AppIcon(
                          AppIcons.camera,
                          size: 22,
                          color: AppColors.textTertiary,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TextButton(
                        onPressed: _pickAvatar,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          hasAvatar ? '更换' : '选择照片',
                          style: AppTextStyles.bodyStrong.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      if (hasAvatar) ...[
                        const SizedBox(width: AppSpacing.md),
                        TextButton(
                          onPressed: _removeAvatar,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            '移除',
                            style: AppTextStyles.bodyStrong.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    hasAvatar
                        ? '点击可更换'
                        : '不设置也可以，会显示名字首字',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 选择头像（相册或拍照）。
  Future<void> _pickAvatar() async {
    final source = await showModalBottomSheet<AvatarSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: AppIcon(AppIcons.image, size: 20),
              title: const Text('从相册选择'),
              onTap: () => Navigator.of(context).pop(AvatarSource.gallery),
            ),
            ListTile(
              leading: AppIcon(AppIcons.camera, size: 20),
              title: const Text('拍照'),
              onTap: () => Navigator.of(context).pop(AvatarSource.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    setState(() => _busy = true);

    final result =
        await ref.read(avatarServiceProvider).pickAndSave(source);

    if (!mounted) return;
    setState(() => _busy = false);

    // 区分三种情况，不再一律报「未选择头像」
    if (result case AvatarPickSuccess(:final path)) {
      setState(() {
        _avatarPath = path;
        // 选了本地头像后清掉远程 URL——
        // 否则本地文件一旦丢失，AppAvatar 会回落到线上头像，
        // 看起来像「换了没生效」
        _avatarUrl = null;
      });
      AppToast.show(context, '已设置头像，记得点保存');
    } else if (result case AvatarPickFailure(:final message)) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('设置头像失败'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    }
    // AvatarPickCancelled：用户主动取消，不提示
  }

  /// 移除头像。
  Future<void> _removeAvatar() async {
    final old = _avatarPath;
    setState(() => _avatarPath = null);
    // 只删本次会话新选的临时文件；
    // 已保存到人物记录里的旧头像等保存时再清理，
    // 否则用户后悔就找不回来了。
    if (old != null && old != _originalAvatarPath) {
      await ref.read(avatarServiceProvider).delete(old);
    }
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

  /// 生日选择：轮盘式（年 / 月 / 日）。
  ///
  /// 旧实现用两个下拉框选月日 + 一个 121 项的下拉选年份，
  /// 用户反馈「列表太长，不符合整体页面」。
  ///
  /// 改成 iOS / Material 通用的三列滚轮：
  /// 一眼看到相邻值，连续滑动不用抬手，高度固定不撑破页面。
  Widget _buildBirthdayPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('生日', style: AppTextStyles.caption),
        const SizedBox(height: AppSpacing.sm),
        BirthdayWheelPicker(
          month: _month,
          day: _day,
          year: _year,
          onChanged: (m, d, y) {
            setState(() {
              _month = m;
              _day = d;
              _year = y;
            });
          },
        ),
        const SizedBox(height: AppSpacing.sm),

        // 一行摘要，让用户确认选了什么
        Row(
          children: [
            Text(
              _birthdaySummary(),
              style: AppTextStyles.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (_year == null) ...[
              const SizedBox(width: AppSpacing.xs),
              Text(
                '（未填年份，不计算年龄）',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textDisabled,
                ),
              ),
            ],
          ],
        ),

        // 闰日提示
        if (_month == 2 && _day == 29) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '2 月 29 日在平年会按 2 月 28 日提醒',
            style: AppTextStyles.label.copyWith(color: AppColors.primary),
          ),
        ],

        // 年龄提示
        if (_year != null && _ageHint().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            _ageHint(),
            style: AppTextStyles.label.copyWith(color: AppColors.primary),
          ),
        ],
      ],
    );
  }

  /// 生日摘要文本，如「3 月 24 日 · 双鱼座」。
  String _birthdaySummary() {
    const names = [
      '摩羯座', '水瓶座', '双鱼座', '白羊座', '金牛座', '双子座',
      '巨蟹座', '狮子座', '处女座', '天秤座', '天蝎座', '射手座',
    ];
    const starts = [20, 19, 21, 20, 21, 22, 23, 23, 23, 24, 23, 22];
    final idx = _day < starts[_month - 1]
        ? _month - 1
        : _month % 12;
    return '$_month 月 $_day 日 · ${names[idx]}';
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
      AppToast.show(context, '请填写名字');
      return;
    }

    // 月份/日期合法性校验
    //
    // 滚轮理论上不会产生非法值，但用户可能通过极端操作
    // （快速滑动、外部数据导入）造成越界。这里挡一道，
    // 避免把 0 月 0 日这类坏数据写进数据库——
    // 那种数据会让首页排序和倒计时全部算错。
    if (_month < 1 || _month > 12) {
      AppToast.error(context, '月份无效（$_month），请重新选择');
      return;
    }
    final maxDay = DateTime(2024, _month + 1, 0).day;
    if (_day < 1 || _day > maxDay) {
      AppToast.error(context, '日期无效（$_day），请重新选择');
      return;
    }
    if (_year != null && (_year! < 1900 || _year! > DateTime.now().year)) {
      AppToast.error(context, '年份无效（$_year），请重新选择');
      return;
    }

    if (_saving) return;
    setState(() => _saving = true);

    final repo = ref.read(personRepositoryProvider);
    final now = DateTime.now();
    final originalName = _originalNameController.text.trim();
    final note = _noteController.text.trim();

    try {
      if (_existing != null) {
        await repo.update(
          _existing!.copyWith(
            displayName: name,
            originalName: originalName.isEmpty ? null : originalName,
            note: note.isEmpty ? null : note,
            birthMonth: _month,
            birthDay: _day,
            birthYear: _year,
            avatarPath: _avatarPath,
            avatarUrl: _avatarUrl,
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
            avatarPath: _avatarPath,
            avatarUrl: _avatarUrl,
            source: PersonSource.manual,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e, st) {
      // 之前没有 try-catch，任何异常（唯一索引冲突、
      // 磁盘写满、数据库锁）都会让保存静默失败，
      // 用户只看到「点了没反应」。
      debugPrint('保存人物失败: $e\n$st');
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.error(context, '保存失败：${_friendlyError(e)}');
    }
  }

  /// 把异常翻译成用户能看懂的话。
  String _friendlyError(Object e) {
    final msg = e.toString();
    if (msg.contains('UNIQUE constraint')) {
      return '这个名字已经存在了，换一个名字试试';
    }
    if (msg.contains('disk') || msg.contains('full')) {
      return '存储空间不足，请清理后再试';
    }
    if (msg.contains('locked') || msg.contains('busy')) {
      return '数据库正忙，请稍后再试';
    }
    // 兜底：截断原始信息，避免弹窗被撑爆
    return msg.length > 60 ? '${msg.substring(0, 60)}…' : msg;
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
    // 删除后要清除对应通知，否则会弹给不存在的人
    await ref.read(reminderServiceProvider).reschedule();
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
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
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
