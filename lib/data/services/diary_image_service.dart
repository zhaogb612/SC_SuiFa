/// 日记图片：选取、转 WebP、存储。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么转 WebP
/// ═══════════════════════════════════════════════════════════════
///
/// 同一张照片：
/// · JPEG 原始（手机拍照）  4–8 MB
/// · JPEG 压缩后（质量 85） 800 KB–1.5 MB
/// · **WebP 压缩后**        300–600 KB
///
/// WebP 在同等观感下体积约为 JPEG 的 30–50%，
/// 对「手机存储有限 + 备份要打包」的场景收益很大。
/// Android 4.0+ 原生支持解码，无兼容问题。
///
/// ═══════════════════════════════════════════════════════════════
///  为什么用纯 Dart 的 image 包而不是 flutter_image_compress
/// ═══════════════════════════════════════════════════════════════
///
/// 原本用 flutter_image_compress（原生实现，更快），但它的
/// Android 实现依赖 Kotlin 1.8.20 编译器（52 MB jar），
/// 在这台机器上下载反复卡死，构建根本走不完。
///
/// 换成纯 Dart 的 image 包：
/// · 无原生依赖，不碰 Gradle 下载
/// · 构建稳定
/// · 代价：编码较慢（1600px 图片约 1–2 秒）
///
/// 对「插入一张图」这种低频操作，1–2 秒完全可以接受，
/// 换来的是构建可靠性。这是正确的取舍。
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// 图片选取结果。
sealed class ImagePickResult {
  /// 供子类使用。
  const ImagePickResult();

  /// 成功。
  const factory ImagePickResult.success(String path) = ImagePickSuccess;

  /// 用户取消。
  const factory ImagePickResult.cancelled() = ImagePickCancelled;

  /// 失败。
  const factory ImagePickResult.failure(String message) = ImagePickFailure;
}

/// 成功。
class ImagePickSuccess extends ImagePickResult {
  /// 创建成功结果。
  const ImagePickSuccess(this.path);

  /// WebP 文件路径。
  final String path;
}

/// 用户取消。
class ImagePickCancelled extends ImagePickResult {
  /// 创建取消结果。
  const ImagePickCancelled();
}

/// 失败。
class ImagePickFailure extends ImagePickResult {
  /// 创建失败结果。
  const ImagePickFailure(this.message);

  /// 原因。
  final String message;
}

/// 日记图片服务。
class DiaryImageService {
  /// 创建服务。
  DiaryImageService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// 图片目录名。
  static const String dirName = 'diary_images';

  /// 长边最大像素。
  static const int maxDimension = 1600;

  /// WebP 质量（0–100）。
  static const int quality = 80;

  /// 从相册选图并转为 WebP。
  Future<ImagePickResult> pickAndConvert() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        // 交给 image_picker 先做一次粗压缩：
        // 它走平台原生解码，比纯 Dart 快得多，
        // 可以显著减少后续 Dart 端的内存与 CPU 压力。
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 92,
      );

      if (picked == null) {
        return const ImagePickResult.cancelled();
      }

      final converted = await _convertToWebP(picked.path);
      if (converted == null) {
        return const ImagePickResult.failure(
          '图片转换失败。\n可能是不支持的格式，或存储空间不足。',
        );
      }

      return ImagePickResult.success(converted);
    } catch (e) {
      debugPrint('选取图片失败: $e');
      return ImagePickResult.failure('无法打开相册：$e');
    }
  }

  /// 把任意图片文件转成 WebP 并存入应用目录。
  ///
  /// 编码放在后台 isolate，避免阻塞 UI。
  /// 返回 null 表示失败。
  Future<String?> _convertToWebP(String sourcePath) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists()) return null;

      final originalSize = await src.length();
      final bytes = await src.readAsBytes();

      final dir = await _imageDir();
      final name = 'img_${DateTime.now().millisecondsSinceEpoch}.webp';
      final destPath = '${dir.path}/$name';

      // 编解码都很吃 CPU，放到独立 isolate 里，
      // 期间 UI 不会卡顿（能继续显示「处理中」指示）。
      final result = await _encodeInIsolate(
        bytes: bytes,
        quality: quality,
        maxDimension: maxDimension,
      );

      if (result == null) return null;

      final out = File(destPath);
      await out.writeAsBytes(result, flush: true);

      if (!await out.exists() || await out.length() == 0) {
        return null;
      }

      debugPrint(
        '图片已转为 WebP: '
        '${(originalSize / 1024).toStringAsFixed(0)} KB → '
        '${(await out.length() / 1024).toStringAsFixed(0)} KB',
      );

      return destPath;
    } catch (e) {
      debugPrint('WebP 转换失败: $e');
      return null;
    }
  }

  /// 在后台 isolate 里做解码 → 缩放 → WebP 编码。
  static Future<Uint8List?> _encodeInIsolate({
    required Uint8List bytes,
    required int quality,
    required int maxDimension,
  }) async {
    try {
      return await compute(_encodeTask, _EncodeArgs(
        bytes: bytes,
        quality: quality,
        maxDimension: maxDimension,
      ));
    } catch (e) {
      debugPrint('WebP 编码失败: $e');
      return null;
    }
  }

  /// 删除图片文件。
  Future<void> delete(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('删除图片失败: $e');
    }
  }

  Future<Directory> _imageDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$dirName');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }
}

/// 编码任务的参数（isolate 间只传基本类型）。
class _EncodeArgs {
  const _EncodeArgs({
    required this.bytes,
    required this.quality,
    required this.maxDimension,
  });

  final Uint8List bytes;
  final int quality;
  final int maxDimension;
}

/// 编码任务（必须是顶层函数，isolate 才能找到）。
Uint8List? _encodeTask(_EncodeArgs args) {
  try {
    // 解码
    final decoded = img.decodeImage(args.bytes);
    if (decoded == null) return null;

    // 缩放：只缩不放
    final longEdge =
        decoded.width > decoded.height ? decoded.width : decoded.height;

    img.Image target = decoded;
    if (longEdge > args.maxDimension) {
      target = decoded.width >= decoded.height
          ? img.copyResize(
              decoded,
              width: args.maxDimension,
              interpolation: img.Interpolation.average,
            )
          : img.copyResize(
              decoded,
              height: args.maxDimension,
              interpolation: img.Interpolation.average,
            );
    }

    // 编码为 WebP
    return Uint8List.fromList(
      img.encodeWebP(target, quality: args.quality),
    );
  } catch (_) {
    return null;
  }
}
