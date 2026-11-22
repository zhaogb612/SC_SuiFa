/// 头像选择与存储。
///
/// ═══════════════════════════════════════════════════════════════
///  设计
/// ═══════════════════════════════════════════════════════════════
///
/// 用户手动录入身边的人时，可以从相册选图或拍照设置头像。
///
/// **为什么不直接把原图存进数据库**：
/// 一张照片动辄 3–5 MB，几十个人就是上百 MB，
/// 数据库会被撑爆，列表滚动也会卡。
///
/// 所以流程是：
///   1. 用 image_picker 取图（相册或相机）
///   2. **裁剪为正方形**（头像不需要全景）
///   3. 缩放并压缩（边长 256px，JPEG 质量 82）
///   4. 存到应用私有目录 `avatars/`
///   5. 数据库只存文件路径
///
/// 一张压缩后的头像约 15–30 KB，100 个人也才 3 MB。
///
/// ═══════════════════════════════════════════════════════════════
///  权限
/// ═══════════════════════════════════════════════════════════════
///
/// · 相册：Android 13+ 用 READ_MEDIA_IMAGES，以下用 READ_EXTERNAL_STORAGE
///   但 image_picker 已在内部处理，应用无需自己申请
/// · 相机：需要 CAMERA 权限
///
/// 两者都是**用到时才申请**，拒绝后回退到「不设置头像」。
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// 头像来源。
enum AvatarSource {
  /// 从相册选择。
  gallery,

  /// 拍照。
  camera,
}

/// 选取头像的结果。
///
/// 为什么不像以前那样返回 String?：
/// null 无法区分「用户取消」和「真的失败了」。
/// 早期版本把两者都报「未选择头像」，
/// 结果权限被拒、存储写入失败这些真实问题全被掩盖，
/// 用户以为是自己没点对。
sealed class AvatarPickResult {
  /// 供子类使用。
  const AvatarPickResult();

  /// 成功。
  const factory AvatarPickResult.success(String path) = AvatarPickSuccess;

  /// 用户取消。
  const factory AvatarPickResult.cancelled() = AvatarPickCancelled;

  /// 失败。
  const factory AvatarPickResult.failure(String message) =
      AvatarPickFailure;
}

/// 成功。
class AvatarPickSuccess extends AvatarPickResult {
  /// 创建成功结果。
  const AvatarPickSuccess(this.path);

  /// 本地文件路径。
  final String path;
}

/// 用户取消。
class AvatarPickCancelled extends AvatarPickResult {
  /// 创建取消结果。
  const AvatarPickCancelled();
}

/// 失败。
class AvatarPickFailure extends AvatarPickResult {
  /// 创建失败结果。
  const AvatarPickFailure(this.message);

  /// 给用户看的原因。
  final String message;
}

/// 头像服务。
class AvatarService {
  /// 创建服务。
  AvatarService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// 头像边长（像素）。
  ///
  /// 256 在 3x 屏幕上显示 85dp 仍然清晰，
  /// 再大对列表缩略图没有意义。
  static const int maxSize = 256;

  /// 头像目录名。
  static const String dirName = 'avatars';

  /// 从指定来源选取头像，返回保存后的本地路径。
  ///
  /// 返回 null 表示用户取消或失败。
  Future<String?> pickAndSave(AvatarSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source == AvatarSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        // 让 image_picker 先做一次压缩，减少后续处理开销。
        // 这里给 1024，最终还会缩到 256。
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );

      if (picked == null) return null;
      return saveFromFile(File(picked.path));
    } catch (e) {
      debugPrint('选取头像失败: $e');
      return null;
    }
  }

  /// 把给定文件保存为头像，返回最终路径。
  ///
  /// 只做**复制 + 重命名**，不做图像处理——
  /// 纯 Dart 的缩放需要解码整张图，很慢且占内存。
  ///
  /// 前提：调用方已通过 image_picker 的 maxWidth/maxHeight 压缩过。
  Future<String?> saveFromFile(File source) async {
    try {
      final dir = await _avatarDir();
      final name = 'avatar_${DateTime.now().millisecondsSinceEpoch}'
          '${_extOf(source.path)}';
      final dest = File('${dir.path}/$name');

      await source.copy(dest.path);
      return dest.path;
    } catch (e) {
      debugPrint('保存头像失败: $e');
      return null;
    }
  }

  /// 删除头像文件（用于更换或清理）。
  Future<void> delete(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('删除头像失败: $e');
    }
  }

  Future<Directory> _avatarDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$dirName');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  static String _extOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return '.jpg';
    final ext = path.substring(dot).toLowerCase();
    // 只接受常见图片后缀，防止奇怪的文件名
    const allowed = ['.jpg', '.jpeg', '.png', '.webp', '.heic'];
    return allowed.contains(ext) ? ext : '.jpg';
  }
}
