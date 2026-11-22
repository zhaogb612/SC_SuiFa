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
  const DocImportResult({required this.fileName, required this.content});

  /// 原文件名。
  final String fileName;

  /// 文本内容。
  final String content;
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

  /// 从手机选择一个文本文件并读入内容。
  ///
  /// 返回 null 表示用户取消。
  Future<DocImportResult?> pickDocument() async {
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: '选择要导入的文档',
        // 只允许文本类，避免用户选到图片/视频后读出一堆乱码
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md', 'markdown', 'log', 'csv'],
      );

      if (picked.isEmpty) return null;

      final file = picked.first;
      if (file.path == null || file.path!.isEmpty) {
        throw Exception('无法读取文件路径');
      }

      final f = File(file.path!);
      if (!await f.exists()) {
        throw Exception('文件不存在');
      }

      // 限制大小：日记正文不需要读入几 MB 的日志文件
      final size = await f.length();
      if (size > 1024 * 1024) {
        throw Exception(
          '文件太大（${(size / 1024 / 1024).toStringAsFixed(1)} MB）。\n'
          '日记最多导入 1 MB 的文本。',
        );
      }

      final content = await f.readAsString();

      return DocImportResult(
        fileName: file.name,
        content: content,
      );
    } catch (e) {
      debugPrint('导入文档失败: $e');
      rethrow;
    }
  }
}
