/// 备份与恢复页（加密压缩包）。
///
/// ═══════════════════════════════════════════════════════════════
///  设计
/// ═══════════════════════════════════════════════════════════════
///
/// 导出：用户设置密码 → 打包（含头像）→ 加密 → 系统文件选择器保存
/// 导入：系统文件选择器选文件 → 输入密码 → 解密还原
///
/// 密码由用户自己定，不是应用的登录密码。
/// 每次导出都要输一次，避免误操作，也让用户对「密码丢失即无法恢复」
/// 有明确认知。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/providers.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/services/backup_service.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import '../diary/diary_providers.dart';
import '../home/home_providers.dart';

/// 备份服务 Provider。
final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    personRepository: ref.watch(personRepositoryProvider),
    diaryRepository: ref.watch(diaryRepositoryProvider),
  );
});

/// 备份与恢复页。
class BackupPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  bool _busy = false;
  BackupResult? _lastExport;
  RestoreResult? _lastImport;
  String? _error;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('备份与恢复'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.huge,
        ),
        children: [
          _buildIntro(),
          const SizedBox(height: AppSpacing.xl),
          _buildExportSection(),
          if (_lastExport != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildExportResult(_lastExport!),
          ],
          const SizedBox(height: AppSpacing.xxl),
          _buildImportSection(),
          if (_lastImport != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildImportResult(_lastImport!),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildError(_error!),
          ],
        ],
      ),
    );
  }

  // ── 说明 ────────────────────────────────────────────────────

  Widget _buildIntro() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.lock,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('备份包含什么', style: AppTextStyles.bodyStrong),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '· 全部人物（含生日、备注、头像图片）\n'
            '· 全部提醒规则\n'
            '· 全部普通日记（含格式）\n\n'
            '文件会被打包并用你设置的密码加密，'
            '没有密码无法打开。\n'
            '加密日记是独立数据库，不在此备份中。',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ── 导出 ────────────────────────────────────────────────────

  Widget _buildExportSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('导出备份', style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '会要求你设置一个备份密码（至少 6 位）。\n'
          '请务必记住它——忘记后备份无法恢复。',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _export,
            icon: const AppIcon(
              AppIcons.download,
              size: 16,
              color: AppColors.white,
            ),
            label: Text(_busy ? '处理中…' : '导出加密备份'),
          ),
        ),
      ],
    );
  }

  Widget _buildExportResult(BackupResult r) {
    return _ResultCard(
      icon: AppIcons.lock,
      color: AppColors.success,
      title: '导出成功',
      lines: [
        '${r.personCount} 个人物 · ${r.diaryCount} 篇日记 · '
            '${r.avatarCount} 张头像',
        '文件大小 ${(r.byteSize / 1024).toStringAsFixed(1)} KB',
        '已加密，需要密码才能打开',
      ],
    );
  }

  // ── 导入 ────────────────────────────────────────────────────

  Widget _buildImportSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('从备份恢复', style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '选择之前导出的 .sjb 备份文件，并输入当时的密码。\n'
          '已存在的人物与日记会自动跳过，不会覆盖现有数据。',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _import,
            icon: const AppIcon(AppIcons.upload, size: 16),
            label: const Text('选择备份文件'),
          ),
        ),
      ],
    );
  }

  Widget _buildImportResult(RestoreResult r) {
    return _ResultCard(
      icon: AppIcons.upload,
      color: AppColors.success,
      title: '恢复完成',
      lines: [
        '新增 ${r.personCount} 个人物 · ${r.diaryCount} 篇日记 · '
            '${r.avatarCount} 张头像',
        '已存在的条目已自动跳过',
        if (r.warning != null) r.warning!,
      ],
    );
  }

  Widget _buildError(String message) {
    return _ResultCard(
      icon: AppIcons.shield,
      color: AppColors.danger,
      title: '操作失败',
      lines: [message],
    );
  }

  // ── 操作 ────────────────────────────────────────────────────

  Future<void> _export() async {
    // 让用户设置备份密码
    final password = await _askPassword(
      title: '设置备份密码',
      description: '这个密码用于加密备份文件。\n'
          '请务必记住——忘记后备份将无法恢复。',
      requireConfirm: true,
    );

    if (password == null) return;

    setState(() {
      _busy = true;
      _error = null;
      _lastExport = null;
    });

    try {
      final result = await ref
          .read(backupServiceProvider)
          .exportEncrypted(password: password);

      if (!mounted) return;

      setState(() {
        _busy = false;
        if (result == null) {
          // 用户取消了保存对话框
        } else {
          _lastExport = result;
        }
      });
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '导出失败：$e';
        _busy = false;
      });
    }
  }

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
      _lastImport = null;
    });

    try {
      // 1. 选文件
      final picked = await FilePicker.pickFiles(
        dialogTitle: '选择备份文件',
        type: FileType.any,
      );

      if (picked.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      final file = picked.first;
      if (file.path == null || file.path!.isEmpty) {
        if (!mounted) return;
        setState(() {
          _error = '无法读取该文件。请把备份复制到「下载」目录后重试。';
          _busy = false;
        });
        return;
      }

      final bytes = await File(file.path!).readAsBytes();

      if (!mounted) return;
      setState(() => _busy = false);

      // 2. 要密码
      final password = await _askPassword(
        title: '输入备份密码',
        description: '请输入导出这份备份时设置的密码。',
        requireConfirm: false,
      );

      if (password == null || !mounted) return;

      setState(() => _busy = true);

      // 3. 解密还原
      final result = await ref.read(backupServiceProvider).restoreEncrypted(
            bytes: Uint8List.fromList(bytes),
            password: password,
          );

      if (!mounted) return;

      setState(() {
        _lastImport = result;
        _busy = false;
      });

      ref.invalidate(personListProvider);
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '恢复失败：$e';
        _busy = false;
      });
    }
  }

  /// 弹出密码输入框。
  ///
  /// [requireConfirm] 为 true 时要求输入两次（设置新密码）。
  Future<String?> _askPassword({
    required String title,
    required String description,
    required bool requireConfirm,
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) => _PasswordDialog(
        title: title,
        description: description,
        requireConfirm: requireConfirm,
      ),
    );
  }
}

/// 密码输入对话框。
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({
    required this.title,
    required this.description,
    required this.requireConfirm,
  });

  final String title;
  final String description;
  final bool requireConfirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;
  bool _obscure = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.description,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _passwordController,
            obscureText: _obscure,
            autofocus: true,
            style: AppTextStyles.body,
            decoration: InputDecoration(
              hintText: '密码（至少 6 位）',
              suffixIcon: IconButton(
                icon: AppIcon(
                  AppIcons.lock,
                  size: 16,
                  color: _obscure
                      ? AppColors.textTertiary
                      : AppColors.primary,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          if (widget.requireConfirm) ...[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _confirmController,
              obscureText: _obscure,
              style: AppTextStyles.body,
              decoration: const InputDecoration(hintText: '再输一次'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.danger,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text('确定'),
        ),
      ],
    );
  }

  void _submit() {
    final pwd = _passwordController.text;

    if (pwd.length < 6) {
      setState(() => _error = '密码至少 6 位');
      return;
    }

    if (widget.requireConfirm && pwd != _confirmController.text) {
      setState(() => _error = '两次输入的密码不一致');
      return;
    }

    Navigator.of(context).pop(pwd);
  }
}

/// 结果卡片。
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.lines,
  });

  final String icon;
  final Color color;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(icon, size: 15, color: color),
              const SizedBox(width: AppSpacing.xs),
              Text(
                title,
                style: AppTextStyles.bodyStrong.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                line,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
