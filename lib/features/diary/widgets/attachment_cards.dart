/// 日记里的可交互附件卡片：录音、文件。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么要做成卡片而不是文本
/// ═══════════════════════════════════════════════════════════════
///
/// 早期实现把录音/文件当作一行纯文本塞进正文：
///
///     🎙 录音附件 rec_123.m4a 12s
///     导入自 xxx.txt
///
/// 用户反馈：
/// · 「录音好了，显示一个带表情的文件，但播放不了，也删不掉」
/// · 「导入文件后不是呈现一个文件，而是把内容全复制上来」
///
/// 这完全合理——用户期待的是一个**可交互的附件**，
/// 有播放条、有文件名、有删除按钮，而不是一串文本。
///
/// 现在改用 Quill 的 CustomBlockEmbed：
/// · 录音 → 带进度条和播放/暂停的卡片
/// · 文件 → 显示文件名和大小，点击用系统应用打开
/// · 两者右侧都有移除按钮
///
/// ═══════════════════════════════════════════════════════════════
///  数据格式
/// ═══════════════════════════════════════════════════════════════
///
/// embed 的 data 是 JSON 字符串：
///   录音：{"type":"audio","path":"/abs/rec.m4a","name":"rec.m4a","seconds":12}
///   文件：{"type":"file","path":"/abs/doc.pdf","name":"报告.pdf","size":204800}
///
/// 存绝对路径便于播放/打开；
/// 备份时按文件名打包，还原后重写路径。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_toast.dart';

/// 附件 embed 的类型标识。
abstract final class AttachmentEmbedType {
  /// 录音。
  static const String audio = 'sui-jian-audio';

  /// 文件。
  static const String file = 'sui-jian-file';
}

/// 附件元数据。
class AttachmentMeta {
  /// 创建元数据。
  const AttachmentMeta({
    required this.path,
    required this.name,
    this.seconds = 0,
    this.size = 0,
  });

  /// 本地绝对路径。
  final String path;

  /// 文件名（含扩展名）。
  final String name;

  /// 录音时长（秒）。
  final int seconds;

  /// 文件大小（字节）。
  final int size;

  /// 序列化为 embed 的 data。
  String encode(String type) => jsonEncode({
        'type': type,
        'path': path,
        'name': name,
        'seconds': seconds,
        'size': size,
      });

  /// 从 embed 的 data 解析。
  static AttachmentMeta? decode(Object? data) {
    if (data is! String || data.isEmpty) return null;
    try {
      final m = jsonDecode(data) as Map<String, dynamic>;
      final path = m['path'] as String?;
      final name = m['name'] as String?;
      if (path == null || name == null) return null;
      return AttachmentMeta(
        path: path,
        name: name,
        seconds: (m['seconds'] as int?) ?? 0,
        size: (m['size'] as int?) ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// 格式化文件大小。
  String get sizeLabel {
    if (size <= 0) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    }
    return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  /// 格式化时长。
  String get durationLabel {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// 录音卡片（可播放）。
class AudioAttachmentCard extends StatefulWidget {
  /// 创建卡片。
  const AudioAttachmentCard({
    required this.meta,
    super.key,
    this.onRemove,
  });

  /// 元数据。
  final AttachmentMeta meta;

  /// 移除回调。
  final VoidCallback? onRemove;

  @override
  State<AudioAttachmentCard> createState() => _AudioAttachmentCardState();
}

class _AudioAttachmentCardState extends State<AudioAttachmentCard> {
  AudioPlayer? _player;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _total = Duration.zero;
  bool _available = true;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;

  @override
  void initState() {
    super.initState();
    _checkAvailability();
  }

  Future<void> _checkAvailability() async {
    final ok = await File(widget.meta.path).exists();
    if (!mounted) return;
    setState(() => _available = ok);
  }

  Future<void> _togglePlay() async {
    if (!_available) return;

    try {
      if (_player == null) {
        final p = AudioPlayer();
        _player = p;

        _stateSub = p.playerStateStream.listen((s) {
          if (!mounted) return;
          setState(() {
            _playing = s.playing &&
                s.processingState != ProcessingState.completed;
          });
          if (s.processingState == ProcessingState.completed) {
            p.seek(Duration.zero);
            p.pause();
          }
        });

        _posSub = p.positionStream.listen((pos) {
          if (!mounted) return;
          setState(() => _position = pos);
        });

        _durSub = p.durationStream.listen((d) {
          if (!mounted || d == null) return;
          setState(() => _total = d);
        });

        await p.setFilePath(widget.meta.path);
      }

      if (_playing) {
        await _player!.pause();
      } else {
        await _player!.play();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _available = false);
      AppToast.show(context, '无法播放这段录音');
    }
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _total.inMilliseconds > 0
        ? (_position.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final shownTotal = _total.inSeconds > 0
        ? _total
        : Duration(seconds: widget.meta.seconds);

    return _AttachmentShell(
      icon: AppIcons.camera,
      iconColor: AppColors.primary,
      title: _available ? '录音' : '录音（文件缺失）',
      subtitle: _available
          ? '${_fmt(_position)} / ${_fmt(shownTotal)}'
          : '文件已不存在',
      onRemove: widget.onRemove,
      child: _available
          ? Row(
              children: [
                // 播放按钮
                Material(
                  color: AppColors.primarySoft,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: _togglePlay,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: Center(
                        child: AppIcon(
                          _playing ? AppIcons.bellOff : AppIcons.bell,
                          size: 15,
                          color: AppColors.primary,
                          semanticLabel: _playing ? '暂停' : '播放',
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                // 进度条
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: AppColors.hairline,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : null,
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// 文件卡片（可点击用系统应用打开）。
class FileAttachmentCard extends StatelessWidget {
  /// 创建卡片。
  const FileAttachmentCard({
    required this.meta,
    super.key,
    this.onRemove,
  });

  /// 元数据。
  final AttachmentMeta meta;

  /// 移除回调。
  final VoidCallback? onRemove;

  Future<void> _open(BuildContext context) async {
    final file = File(meta.path);
    if (!await file.exists()) {
      if (!context.mounted) return;
      AppToast.show(context, '文件已不存在');
      return;
    }

    final result = await OpenFilex.open(meta.path);
    if (result.type != ResultType.done && context.mounted) {
      AppToast.show(context, 
            '没有能打开 .${_extOf(meta.name)} 的应用',
          );
    }
  }

  static String _extOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '该类型';
    return name.substring(dot + 1).toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    return _AttachmentShell(
      icon: AppIcons.upload,
      iconColor: AppColors.primary,
      title: meta.name,
      subtitle: meta.sizeLabel.isEmpty ? '文件' : meta.sizeLabel,
      onRemove: onRemove,
      onTap: () => _open(context),
    );
  }
}

/// 附件卡片的通用外观。
class _AttachmentShell extends StatelessWidget {
  const _AttachmentShell({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.child,
    this.onTap,
    this.onRemove,
  });

  final String icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? child;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    // ═══════════════════════════════════════════════════════
    //  拦截点击，避免触发 Quill 的选区工具栏
    // ═══════════════════════════════════════════════════════
    //
    // 用户反馈：「点击卡片背后会出现『编辑』」。
    //
    // 那是 Quill 的 showToolbar——点击卡片时触摸穿透到编辑器，
    // 光标落到相邻行，于是浮出复制/粘贴/编辑菜单。
    //
    // Listener 在这里吞掉 pointer 事件，
    // 卡片内部的按钮仍能正常工作，但不会传到下面的编辑器。
    return Listener(
      onPointerDown: (_) {},
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Material(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Center(
                        child: AppIcon(icon, size: 15, color: iconColor),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            subtitle,
                            style: AppTextStyles.label.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onRemove != null)
                      GestureDetector(
                        onTap: onRemove,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: AppIcon(
                            AppIcons.trash,
                            size: 14,
                            color: AppColors.textTertiary,
                            semanticLabel: '移除附件',
                          ),
                        ),
                      ),
                  ],
                ),
                if (child != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  child!,
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
