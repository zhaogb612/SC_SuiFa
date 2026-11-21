/// 权限状态的数据模型与 Provider。
///
/// 设计原则（见 `docs/04-权限设计.md`）：
/// - 所有权限均非必需，拒绝任何一项 App 都可用
/// - 每项权限独立开关，用户可随时在设置页关闭
/// - 拒绝后优雅降级，不阻断核心功能
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// 单个权限的状态。
class PermissionState {
  /// 创建权限状态。
  const PermissionState({
    required this.kind,
    required this.granted,
    this.permanentlyDenied = false,
  });

  /// 权限类型。
  final AppPermission kind;

  /// 是否已授予。
  final bool granted;

  /// 是否被永久拒绝（用户勾选了「不再询问」）。
  ///
  /// 此时应用无法再弹出系统对话框，只能引导用户去系统设置。
  final bool permanentlyDenied;

  /// 是否需要跳转系统设置才能开启。
  bool get requiresSettings => !granted && permanentlyDenied;
}

/// 应用关心的权限类型。
enum AppPermission {
  /// 通知权限（Android 13+）。
  notification(
    label: '通知提醒',
    description: '在生日当天提醒你',
    degradedHint: '关闭后将收不到任何生日提醒',
  ),

  /// 精确闹钟（Android 12+）。
  exactAlarm(
    label: '精确提醒',
    description: '让提醒准点到达，误差小于 1 分钟',
    degradedHint: '关闭时系统可能延迟约 15 分钟触发',
  ),

  /// 电池优化白名单。
  batteryOptimization(
    label: '后台可靠提醒',
    description: '防止系统清理后台导致提醒失效',
    degradedHint: '部分手机（小米/华为/OPPO 等）可能延迟或吞掉提醒',
  ),

  /// 生物识别（用于加密日记解锁）。
  biometric(
    label: '指纹解锁日记',
    description: '用指纹快速打开加密日记',
    degradedHint: '关闭后需每次输入密码',
  );

  const AppPermission({
    required this.label,
    required this.description,
    required this.degradedHint,
  });

  /// 界面显示名称。
  final String label;

  /// 用途说明（给用户看）。
  final String description;

  /// 拒绝/关闭后的影响说明。
  final String degradedHint;
}

/// 权限服务接口。
abstract interface class PermissionService {
  /// 查询某项权限的当前状态。
  Future<PermissionState> check(AppPermission permission);

  /// 请求某项权限。
  ///
  /// 返回请求后的状态。用户拒绝时不抛异常，只是 `granted` 为 false。
  Future<PermissionState> request(AppPermission permission);

  /// 打开系统设置页（用于已被永久拒绝的情况）。
  Future<bool> openSettings();
}

/// 基于 `permission_handler` 的实现。
class PermissionHandlerService implements PermissionService {
  /// 创建服务。
  const PermissionHandlerService();

  @override
  Future<PermissionState> check(AppPermission permission) async {
    final p = _map(permission);
    if (p == null) {
      // 非 Android 运行时权限（如生物识别），交由调用方处理。
      return PermissionState(kind: permission, granted: false);
    }
    final status = await p.status;

    return PermissionState(
      kind: permission,
      granted: status.isGranted,
      permanentlyDenied: status.isPermanentlyDenied,
    );
  }

  @override
  Future<PermissionState> request(AppPermission permission) async {
    final p = _map(permission);
    if (p == null) {
      return PermissionState(kind: permission, granted: false);
    }
    final status = await p.request();

    return PermissionState(
      kind: permission,
      granted: status.isGranted,
      permanentlyDenied: status.isPermanentlyDenied,
    );
  }

  @override
  Future<bool> openSettings() => openAppSettings();

  /// 把 [AppPermission] 映射为 `permission_handler` 的 [Permission]。
  ///
  /// 返回 null 表示该权限不归 `permission_handler` 管
  /// （如生物识别由 `local_auth` 处理，不是 Android 运行时权限）。
  Permission? _map(AppPermission permission) {
    return switch (permission) {
      AppPermission.notification => Permission.notification,
      AppPermission.exactAlarm => Permission.scheduleExactAlarm,
      AppPermission.batteryOptimization =>
        Permission.ignoreBatteryOptimizations,
      // 生物识别由 local_auth 在解锁时直接调用，不在此处查询。
      AppPermission.biometric => null,
    };
  }
}

/// 权限服务 Provider。
final permissionServiceProvider = Provider<PermissionService>((ref) {
  return const PermissionHandlerService();
});

/// 查询全部权限状态。
///
/// UI 在设置页 watch 此 Provider，返回后自动刷新。
final permissionStatesProvider =
    FutureProvider<Map<AppPermission, PermissionState>>((ref) async {
  final service = ref.watch(permissionServiceProvider);
  final result = <AppPermission, PermissionState>{};

  for (final permission in AppPermission.values) {
    // 生物识别走 local_auth，此处跳过（它不属于 Android 权限模型）。
    if (permission == AppPermission.biometric) continue;
    result[permission] = await service.check(permission);
  }

  return result;
});
