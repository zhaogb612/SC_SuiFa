/// 日记附件：录音与文档导入。
///
/// ═══════════════════════════════════════════════════════════════
///  设计取舍
/// ═══════════════════════════════════════════════════════════════
///
/// 日记支持两类附件：
/// · **录音**：直接录一段语音，存为 m4a
/// · **文档**：从手机里选 txt/md 文件，读入正文
///
/// 附件本身**不存进数据库**——只存文件路径。
/// 原因：一张照片/一段录音可能几 MB，
/// 数据库会迅速膨胀，备份也会变慢。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么录音不做实时波形
/// ═══════════════════════════════════════════════════════════════
///
/// 参考图里有一个音量波形，做起来需要持续读振幅并重绘，
/// 在低端机上会掉帧。这里改为**计时器 + 简单电平条**，
/// 功能性一致，性能开销小得多。
library;

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// 文档导入的结果。
class DocImportResult {
  /// 创建结果。
  const DocImportResult({
    required this.fileName,
    required this.savedPath,
    required this.size,
  });

  /// 原文件名。
  final String fileName;

  /// 复制到应用目录后的绝对路径。
  final String savedPath;

  /// 文件大小（字节）。
  final int size;
}

/// 附件服务。
class AttachmentService {
  AttachmentService({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;

  /// 附件目录名。
  static const String audioDirName = 'recordings';

  // ═══════════════════════════════════════════════════════════
  //  录音
  // ═══════════════════════════════════════════════════════════

  /// 当前是否正在录音。
  bool _recording = false;

  /// 是否正在录音。
  bool get isRecording => _recording;

  /// 录音开始时间。
  DateTime? _startedAt;

  /// 已录制时长。
  Duration get recordedDuration {
    final start = _startedAt;
    if (start == null) return Duration.zero;
    return DateTime.now().difference(start);
  }

  /// 开始录音。
  ///
  /// 返回 null 表示成功（之后调 [stopRecording] 取路径），
  /// 返回非 null 表示失败原因。
  Future<String?> startRecording() async {
    if (_recording) return '已经在录音了';

    try {
      // 权限检查：被拒时给出明确原因，而不是静默失败
      if (!await _recorder.hasPermission()) {
        return '没有麦克风权限。\n'
            '请到系统「设置 → 应用 → 岁笺 → 权限」里打开麦克风。';
      }

      final dir = await _audioDir();
      final name = 'rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final path = '${dir.path}/$name';

      await _recorder.start(
        const RecordConfig(
          // AAC 在 Android 上兼容性最好，体积也小
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: path,
      );

      _recording = true;
      _startedAt = DateTime.now();
      return null;
    } catch (e) {
      debugPrint('开始录音失败: $e');
      _recording = false;
      _startedAt = null;
      return '无法开始录音：$e';
    }
  }

  /// 停止录音，返回文件路径。
  ///
  /// 返回 null 表示没有录到有效文件。
  Future<String?> stopRecording() async {
    if (!_recording) return null;

    try {
      final path = await _recorder.stop();
      _recording = false;
      _startedAt = null;

      if (path == null || path.isEmpty) return null;

      // 校验文件确实存在且有内容
      final file = File(path);
      if (!await file.exists() || await file.length() == 0) {
        debugPrint('录音文件无效: $path');
        return null;
      }

      return path;
    } catch (e) {
      debugPrint('停止录音失败: $e');
      _recording = false;
      _startedAt = null;
      return null;
    }
  }

  /// 取消录音并删除临时文件。
  Future<void> cancelRecording() async {
    try {
      final path = await _recorder.stop();
      _recording = false;
      _startedAt = null;

      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    } catch (e) {
      debugPrint('取消录音失败: $e');
    }
  }

  /// 释放录音器。
  Future<void> disposeRecorder() async {
    try {
      await _recorder.dispose();
    } catch (_) {
      // 忽略
    }
  }

  /// 删除录音文件。
  Future<void> deleteAudio(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('删除录音失败: $e');
    }
  }

  Future<Directory> _audioDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$audioDirName');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  // ═══════════════════════════════════════════════════════════
  //  文档导入
  // ═══════════════════════════════════════════════════════════

  /// 从手机选一个文件，**复制到应用目录**并返回路径。
  ///
  /// ═══════════════════════════════════════════════════════
  ///  为什么是复制而不是读取内容
  /// ═══════════════════════════════════════════════════════
  ///
  /// 早期版本把文件内容整段读出来插进正文，
  /// 用户反馈「不是呈现一个文件，而是完整复制上来」。
  ///
  /// 现在改为：复制文件到 attachments/ 目录，
  /// 正文里只存一个引用，点击时用系统应用打开。
  ///
  /// 这样 PDF、Word、图片等**任意类型**都能作为附件，
  /// 不再局限于纯文本。
  Future<DocImportResult?> pickDocument() async {
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: '选择要添加的文件',
        // 不限制类型：作为「附件」而非「正文内容」，
        // 任何文件都有意义（PDF、Word、表格、图片……）
        type: FileType.any,
      );

      if (picked.isEmpty) return null;

      final file = picked.first;
      if (file.path == null || file.path!.isEmpty) {
        throw Exception('无法读取文件路径');
      }

      final src = File(file.path!);
      if (!await src.exists()) {
        throw Exception('文件不存在');
      }

      final size = await src.length();

      // 附件上限 50 MB：再大就不是「日记附件」了，
      // 而且备份会变得非常臃肿
      const maxSize = 50 * 1024 * 1024;
      if (size > maxSize) {
        throw Exception(
          '文件太大（${(size / 1024 / 1024).toStringAsFixed(1)} MB）。\n'
          '附件最大 50 MB。',
        );
      }

      final dir = await _attachmentDir();
      final safeName = _sanitizeName(file.name);
      final destPath =
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$safeName';

      await src.copy(destPath);

      final dest = File(destPath);
      if (!await dest.exists() || await dest.length() == 0) {
        throw Exception('复制文件失败');
      }

      return DocImportResult(
        fileName: file.name,
        savedPath: destPath,
        size: size,
      );
    } catch (e) {
      debugPrint('导入文件失败: $e');
      rethrow;
    }
  }

  /// 附件目录。
  Future<Directory> _attachmentDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/attachments');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  /// 清理文件名里的非法字符。
  ///
  /// Android 文件系统不允许 / \ : * ? " < > | 等字符，
  /// 且部分文件名可能很长，统一截断。
  static String _sanitizeName(String name) {
    var out = name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
    if (out.length > 80) {
      final dot = out.lastIndexOf('.');
      final ext = dot > 0 ? out.substring(dot) : '';
      out = out.substring(0, 80 - ext.length) + ext;
    }
    return out;
  }
}
