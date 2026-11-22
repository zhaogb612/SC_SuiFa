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
///  尺寸策略
/// ═══════════════════════════════════════════════════════════════
///
/// 长边压到 1600px：
/// · 手机上全屏查看足够清晰（多数手机屏宽 1080–1440）
/// · 再大对日记配图没有意义，只是浪费空间
///
/// 质量 80 是肉眼难辨差异与体积的最佳平衡点。
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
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
        // 先用 image_picker 做一次粗压缩，减少进入转换器时的内存占用
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 95,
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
  /// 返回 null 表示失败。
  Future<String?> _convertToWebP(String sourcePath) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists()) return null;

      final dir = await _imageDir();
      final name = 'img_${DateTime.now().millisecondsSinceEpoch}.webp';
      final destPath = '${dir.path}/$name';

      final result = await FlutterImageCompress.compressAndGetFile(
        sourcePath,
        destPath,
        format: CompressFormat.webp,
        quality: quality,
        // 只缩不放：原图小于 1600 时保持原尺寸
        minWidth: maxDimension,
        minHeight: maxDimension,
        keepExif: false,
      );

      if (result == null) return null;

      // 校验产物
      final out = File(result.path);
      if (!await out.exists() || await out.length() == 0) {
        return null;
      }

      debugPrint(
        '图片已转为 WebP: '
        '${(await src.length() / 1024).toStringAsFixed(0)} KB → '
        '${(await out.length() / 1024).toStringAsFixed(0)} KB',
      );

      return out.path;
    } catch (e) {
      debugPrint('WebP 转换失败: $e');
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

/// 图片资源的本地路径前缀。
///
/// 日记正文里以 `![图片](本地路径)` 的形式引用，
/// 渲染时按这个前缀识别。
const String kDiaryImageScheme = 'sui-jian-image://';
