/// 加密日记页。
///
/// 三种状态：
/// 1. **首次使用**：设置密码
/// 2. **已上锁**：输入密码解锁
/// 3. **已解锁**：显示日记列表
///
/// 设计见 `docs/06-加密日记设计.md` §5。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/repositories/diary_repository.dart';
import '../../domain/models/diary_entry.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'diary_editor_page.dart';
import 'diary_providers.dart';

/// 加密日记页。
class EncryptedDiaryPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const EncryptedDiaryPage({super.key});

  @override
  ConsumerState<EncryptedDiaryPage> createState() => _EncryptedDiaryPageState();
}

class _EncryptedDiaryPageState extends ConsumerState<EncryptedDiaryPage> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _unlocked = false;
  bool _needsSetup = true;
  String? _error;
  bool _busy = false;

  final _lockController = DiaryLockController();

  @override
  void initState() {
    super.initState();
    final repo = ref.read(encryptedDiaryRepositoryProvider);
    _needsSetup = !repo.hasPassword;
    _unlocked = repo.isUnlocked;
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () async {
            // 返回时自动上锁
            if (_unlocked) {
              await ref.read(encryptedDiaryRepositoryProvider).lock();
            }
            if (context.mounted) Navigator.of(context).maybePop();
          },
        ),
        title: const Text('加密日记'),
        actions: [
          if (_unlocked)
            AppIconButton(
              assetPath: AppIcons.lock,
              semanticLabel: '锁定',
              onPressed: _lockNow,
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _unlocked
          ? FloatingActionButton(
              onPressed: _openEditor,
              child: const AppIcon(
                AppIcons.plus,
                size: 24,
                color: AppColors.white,
                semanticLabel: '写加密日记',
              ),
            )
          : null,
    );
  }

  Widget _buildBody() {
    if (_unlocked) return _buildList();
    if (_needsSetup) return _buildSetup();
    return _buildUnlock();
  }

  // ── 首次设置密码 ────────────────────────────────────────────

  Widget _buildSetup() {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      children: [
        const SizedBox(height: AppSpacing.xxl),
        Center(
          child: AppIcon(
            AppIcons.lock,
            size: 56,
            color: AppColors.primary,
            semanticLabel: '加密',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          '设置日记密码',
          style: AppTextStyles.h2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '此密码用于加密你的日记',
          style: AppTextStyles.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxl),
        _buildPasswordField(_passwordController, '密码（至少 6 位）'),
        const SizedBox(height: AppSpacing.md),
        _buildPasswordField(_confirmController, '再输入一次'),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        ElevatedButton(
          onPressed: _busy ? null : _createPassword,
          child: Text(_busy ? '创建中' : '创建'),
        ),
        const SizedBox(height: AppSpacing.lg),
        _buildWarningCard(),
      ],
    );
  }

  /// 密码不可找回的警告。
  ///
  /// 这是本地加密的必然结果，必须让用户在设置前就知道。
  Widget _buildWarningCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.dangerLight,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.shield,
                size: 16,
                color: AppColors.danger,
                semanticLabel: '注意',
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '密码无法找回',
                style: AppTextStyles.bodyStrong.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '日记只保存在这台手机上，没有任何服务端备份。'
            '忘记密码意味着永久丢失所有加密日记。',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Future<void> _createPassword() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (password.length < 6) {
      setState(() => _error = '密码至少 6 位');
      return;
    }
    if (password != confirm) {
      setState(() => _error = '两次输入的密码不一致');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(encryptedDiaryRepositoryProvider).setupPassword(password);
      if (!mounted) return;
      setState(() {
        _unlocked = true;
        _needsSetup = false;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '创建失败：$e';
        _busy = false;
      });
    }
  }

  // ── 解锁 ────────────────────────────────────────────────────

  Widget _buildUnlock() {
    final remaining = _lockController.remainingLockSeconds(DateTime.now());

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      children: [
        const SizedBox(height: AppSpacing.huge),
        Center(
          child: AppIcon(
            AppIcons.lock,
            size: 56,
            color: AppColors.primary,
            semanticLabel: '已加密',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          '输入密码解锁',
          style: AppTextStyles.h2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxl),
        _buildPasswordField(_passwordController, '密码', autofocus: true),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
        if (remaining > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '请等待 $remaining 秒后再试',
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        ElevatedButton(
          onPressed: (remaining > 0 || _busy) ? null : _unlock,
          child: Text(_busy ? '解锁中' : '解锁'),
        ),
      ],
    );
  }

  Future<void> _unlock() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = '请输入密码');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(encryptedDiaryRepositoryProvider).unlock(password);
      _lockController.recordSuccess();
      if (!mounted) return;
      _passwordController.clear();
      setState(() {
        _unlocked = true;
        _busy = false;
      });
    } on WrongPasswordException {
      final lockedUntil = _lockController.recordFailure(DateTime.now());
      if (!mounted) return;
      setState(() {
        _error = lockedUntil != null
            ? '密码错误次数过多，已暂时锁定'
            : '密码错误';
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '解锁失败：$e';
        _busy = false;
      });
    }
  }

  Future<void> _lockNow() async {
    await ref.read(encryptedDiaryRepositoryProvider).lock();
    if (!mounted) return;
    _passwordController.clear();
    setState(() {
      _unlocked = false;
      _error = null;
    });
  }

  // ── 已解锁：列表 ────────────────────────────────────────────

  Widget _buildList() {
    final repo = ref.watch(encryptedDiaryRepositoryProvider);

    return StreamBuilder<List<DiaryEntry>>(
      stream: repo.watchAll(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorState(message: '读取失败：${snapshot.error}');
        }
        if (!snapshot.hasData) return const LoadingState();

        final entries = snapshot.data!;
        if (entries.isEmpty) {
          return EmptyState(
            iconPath: AppIcons.notebook,
            title: '还没有加密日记',
            description: '这里的内容需要密码才能查看',
            actionLabel: '写一篇',
            onAction: _openEditor,
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          itemCount: entries.length,
          separatorBuilder: (_, __) => const Divider(indent: AppSpacing.lg),
          itemBuilder: (context, index) {
            final entry = entries[index];
            return _EncryptedTile(
              entry: entry,
              onTap: () => _openEditor(entry: entry),
            );
          },
        );
      },
    );
  }

  Future<void> _openEditor({DiaryEntry? entry}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DiaryEditorPage(entry: entry, encrypted: true),
      ),
    );
    if (mounted) setState(() {});
  }

  // ── 通用 ────────────────────────────────────────────────────

  Widget _buildPasswordField(
    TextEditingController controller,
    String hint, {
    bool autofocus = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: true,
      autofocus: autofocus,
      style: AppTextStyles.body,
      decoration: InputDecoration(hintText: hint),
      onSubmitted: (_) {
        if (_needsSetup) {
          _createPassword();
        } else {
          _unlock();
        }
      },
    );
  }
}

/// 加密日记列表项。
class _EncryptedTile extends StatelessWidget {
  const _EncryptedTile({required this.entry, required this.onTap});

  final DiaryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('M 月 d 日 EEEE', 'zh_CN');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            AppIcon(
              AppIcons.lock,
              size: 16,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dateFormat.format(entry.entryDate),
                    style: AppTextStyles.label,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    entry.displayTitle,
                    style: AppTextStyles.bodyStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            AppIcon(
              AppIcons.chevronRight,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
