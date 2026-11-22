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
///   2. 缩放并压缩（边长 1024，JPEG 质量 90）
///   3. 复制到应用私有目录 `avatars/`
///   4. 数据库只存文件路径
///
/// ═══════════════════════════════════════════════════════════════
///  ⚠️ 曾经的一个 bug
/// ═══════════════════════════════════════════════════════════════
///
/// [pickAndSave] 一度返回 `Future<String?>`，
/// 而调用方（编辑页）却按 `AvatarPickSuccess` 这类密封类模式匹配。
///
/// 结果：模式**永远匹配不上**，`_avatarPath` 从未被赋值，
/// 用户选完头像后界面毫无变化——表现为「选头像无法加载」。
///
/// 这个 bug 特别隐蔽：编译能过（因为用了 `case` 通配），
/// 没有任何异常，只是行为不对。
///
/// 现在两者严格一致：返回 [AvatarPickResult] 密封类。
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// 头像来源。
enum AvatarSource {
  /// 从相册选择。
  gallery('从相册选择'),

  /// 拍照。
  camera('拍照');

  const AvatarSource(this.label);

  /// 显示名称。
  final String label;
}

/// 选取头像的结果。
///
/// 为什么用密封类而不是返回 `String?`：
/// `null` 无法区分「用户取消」与「真的失败了」。
/// 早期版本把两者都报「未选择头像」，
/// 结果权限被拒、存储写入失败这些真实问题全被掩盖。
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

/// 成功：已保存到本地并返回路径。
class AvatarPickSuccess extends AvatarPickResult {
  /// 创建成功结果。
  const AvatarPickSuccess(this.path);

  /// 本地文件路径。
  final String path;
}

/// 用户主动取消。
class AvatarPickCancelled extends AvatarPickResult {
  /// 创建取消结果。
  const AvatarPickCancelled();
}

/// 失败，附带可读原因。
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

  /// 头像目录名。
  static const String dirName = 'avatars';

  /// 从指定来源选取头像并保存。
  Future<AvatarPickResult> pickAndSave(AvatarSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source == AvatarSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        // 先用 image_picker 压缩，减少后续 IO 与内存
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );

      // null 表示用户在系统选择器里点了取消
      if (picked == null) {
        return const AvatarPickResult.cancelled();
      }

      final saved = await saveFromFile(File(picked.path));
      if (saved == null) {
        return const AvatarPickResult.failure(
          '图片已选中，但保存到应用目录失败。\n'
          '可能是存储空间不足。',
        );
      }

      return AvatarPickResult.success(saved);
    } on PlatformException catch (e) {
      debugPrint('选取头像失败: ${e.code} ${e.message}');
      return AvatarPickResult.failure(_friendlyError(e.code));
    } catch (e) {
      debugPrint('选取头像异常: $e');
      return AvatarPickResult.failure('无法打开相册或相机：$e');
    }
  }

  /// 把给定文件保存为头像，返回最终路径。
  ///
  /// 返回 null 表示保存失败。
  Future<String?> saveFromFile(File source) async {
    try {
      if (!await source.exists()) {
        debugPrint('源文件不存在: ${source.path}');
        return null;
      }

      final dir = await _avatarDir();
      final name = 'avatar_${DateTime.now().millisecondsSinceEpoch}'
          '${_extOf(source.path)}';
      final dest = File('${dir.path}/$name');

      await source.copy(dest.path);

      // 校验副本确实存在且非空——copy 成功但文件为空是可能的
      if (!await dest.exists() || await dest.length() == 0) {
        debugPrint('头像副本无效: ${dest.path}');
        return null;
      }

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

  /// 把平台异常码翻译成用户能懂的话。
  static String _friendlyError(String code) {
    return switch (code) {
      'camera_access_denied' =>
        '没有相机权限。\n请到系统「设置 → 应用 → 岁笺 → 权限」'
            '里打开相机权限。',
      'photo_access_denied' =>
        '没有相册访问权限。\n请到系统「设置 → 应用 → 岁笺 → 权限」'
            '里打开照片权限。',
      'invalid_image' => '这个文件不是有效的图片。',
      'multiple_request' => '上一次选择还没结束，请稍等再试。',
      _ => '无法打开相册或相机（错误码：$code）。',
    };
  }

  static String _extOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return '.jpg';
    final ext = path.substring(dot).toLowerCase();
    const allowed = ['.jpg', '.jpeg', '.png', '.webp', '.heic'];
    return allowed.contains(ext) ? ext : '.jpg';
  }
}
