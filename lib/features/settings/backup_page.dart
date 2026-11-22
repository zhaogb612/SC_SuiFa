/// 备份与恢复页。
///
/// 导出：把全部数据写成一个 JSON 文件，显示路径供用户取用。
/// 导入：从已知备份文件恢复（合并策略，不覆盖现有数据）。
library;

import 'dart:convert';
import 'dart:io';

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
  List<String> _backups = [];

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    final service = ref.read(backupServiceProvider);
    final files = await service.listBackups();
    if (!mounted) return;
    setState(() {
      _backups = files.map((f) => f.path).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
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
          _buildExport(),
          const SizedBox(height: AppSpacing.xl),
          if (_lastExport != null) _buildExportResult(_lastExport!),
          _buildBackupList(),
          const SizedBox(height: AppSpacing.xl),
          _buildImport(),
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
                AppIcons.shield,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('备份包含什么', style: AppTextStyles.bodyStrong),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '全部人物、提醒规则与普通日记。\n'
            '加密日记因本身已加密，不包含在此备份中。',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _buildExport() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('导出', style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _export,
            icon: const AppIcon(
              AppIcons.download,
              size: 16,
              color: AppColors.white,
            ),
            label: Text(_busy ? '处理中…' : '导出全部数据'),
          ),
        ),
      ],
    );
  }

  Widget _buildExportResult(BackupResult r) {
    return _ResultCard(
      icon: AppIcons.download,
      color: AppColors.success,
      title: '导出成功',
      lines: [
        '${r.personCount} 个人物 · ${r.diaryCount} 篇日记',
        '${(r.byteSize / 1024).toStringAsFixed(1)} KB',
        '保存位置：${r.filePath}',
      ],
    );
  }

  Widget _buildBackupList() {
    if (_backups.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xl),
        Text('已有备份', style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.xs),
        for (final path in _backups.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                AppIcon(
                  AppIcons.notebook,
                  size: 14,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    path.split('/').last.split('\\').last,
                    style: AppTextStyles.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _restore(path),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('恢复'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildImport() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('从文件恢复', style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '选择之前导出的备份文件。'
          '已存在的人物与日记会被跳过，不会覆盖你现有的数据。',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _pickAndImport,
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
        '新增 ${r.personCount} 个人物 · ${r.diaryCount} 篇日记',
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

  Future<void> _export() async {
    setState(() {
      _busy = true;
      _error = null;
      _lastExport = null;
    });

    try {
      final result =
          await ref.read(backupServiceProvider).exportToUserLocation();
      if (!mounted) return;

      if (result == null) {
        // 用户取消了保存对话框
        setState(() => _busy = false);
        return;
      }

      setState(() {
        _lastExport = result;
        _busy = false;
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

  /// 从文件恢复。
  ///
  /// ═══════════════════════════════════════════════════════════
  ///  为什么必须用系统文件选择器
  /// ═══════════════════════════════════════════════════════════
  ///
  /// 旧逻辑：只允许从应用私有目录 `backups/` 里选最近 5 个。
  ///
  /// 问题：
  /// · 用户导出时已经选了别的目录（下载、网盘），
  ///   那些文件根本不在私有目录里，无法恢复
  /// · 私有目录里残留的旧备份会先冒出来，
  ///   用户以为「只能用这些」
  /// · 卸载重装后私有目录被清空，备份等于白做
  ///
  /// 现在改用 `FilePicker.pickFiles` 调起系统文件选择器，
  /// 用户能选手机里任何位置的 .json 备份。
  Future<void> _pickAndImport() async {
    setState(() {
      _busy = true;
      _error = null;
      _lastImport = null;
    });

    try {
      // file_picker 13.x：静态方法，**直接返回 List<PlatformFile>**，
      // 不再是旧版的 FilePickerResult 包装对象。
      final picked = await FilePicker.pickFiles(
        dialogTitle: '选择备份文件',
        type: FileType.any,
      );

      if (picked.isEmpty) {
        // 用户取消
        if (mounted) setState(() => _busy = false);
        return;
      }

      final file = picked.first;

      // 优先读文件路径；SAF 的 content:// URI 可能没有可读路径，
      // 此时给出明确提示，而不是静默失败。
      String? content;
      if (file.path != null && file.path!.isNotEmpty) {
        content = await File(file.path!).readAsString();
      }

      if (content == null) {
        if (!mounted) return;
        setState(() {
          _error = '无法读取该文件。请把备份文件复制到'
              '「下载」目录后重试。';
          _busy = false;
        });
        return;
      }

      final imported =
          await ref.read(backupServiceProvider).importFromJson(content);

      if (!mounted) return;
      setState(() {
        _lastImport = imported;
        _busy = false;
      });

      // 刷新首页数据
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

  Future<void> _restore(String path) async {
    setState(() {
      _busy = true;
      _error = null;
      _lastImport = null;
    });

    try {
      final result = await ref.read(backupServiceProvider).import(path);
      if (!mounted) return;
      setState(() {
        _lastImport = result;
        _busy = false;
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
        _error = '恢复失败：$e';
        _busy = false;
      });
    }
  }
}

/// 操作结果卡片。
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
              child: Text(line, style: AppTextStyles.caption),
            ),
        ],
      ),
    );
  }
}
