/// 版本信息与更新检查。
///
/// 用于「关于」页展示当前版本，并可选地检查 GitHub Releases
/// 上的新版本。
///
/// **隐私约定**：检查更新只在用户**主动点击**时发起，
/// 不做后台轮询，不上报任何设备信息。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 应用版本信息。
///
/// 与 `pubspec.yaml` 的 version 保持一致。
/// 修改版本时需同步更新此处——CI 中有一致性检查。
class AppVersion {
  /// 创建版本信息。
  const AppVersion({
    required this.version,
    required this.buildNumber,
    this.channel,
  });

  /// 语义化版本，如 `0.10.0`。
  final String version;

  /// 构建号。
  final int buildNumber;

  /// 发布通道（正式版 / 测试版）。
  ///
  /// 测试版意味着功能可能不完整、存在已知问题。
  /// 界面上必须明确标注，不能让它看起来像稳定版。
  final String? channel;

  /// 完整版本串，含通道标记。
  ///
  /// 形如 `0.27.0 (27) · 测试版`。
  String get full {
    final base = '$version ($buildNumber)';
    final ch = channel;
    return ch == null || ch.isEmpty ? base : '$base · $ch';
  }

  /// 当前版本。
  static const current = AppVersion(
    version: '0.35.0',
    buildNumber: 35,
    channel: '测试版',
  );
}

/// 检查更新的结果。
class UpdateCheckResult {
  /// 创建结果。
  const UpdateCheckResult({
    required this.hasUpdate,
    this.latestVersion,
    this.releaseUrl,
    this.releaseNotes,
    this.error,
  });

  /// 是否有新版本。
  final bool hasUpdate;

  /// 最新版本号。
  final String? latestVersion;

  /// 下载/查看页面地址。
  final String? releaseUrl;

  /// 更新说明。
  final String? releaseNotes;

  /// 错误信息（网络失败等）。
  final String? error;

  /// 检查失败。
  factory UpdateCheckResult.failure(String error) {
    return UpdateCheckResult(hasUpdate: false, error: error);
  }

  /// 已是最新。
  factory UpdateCheckResult.upToDate() {
    return const UpdateCheckResult(hasUpdate: false);
  }
}

/// 更新检查服务接口。
abstract interface class UpdateService {
  /// 检查是否有新版本。
  Future<UpdateCheckResult> checkForUpdate();
}

/// 基于 GitHub Releases 的检查实现。
///
/// 仓库地址需要在 `repositoryOwner` / `repositoryName` 中配置。
/// 若项目尚未发布 Release，会返回失败并提示。
class GitHubUpdateService implements UpdateService {
  /// 创建服务。
  const GitHubUpdateService({
    this.repositoryOwner = 'your-name',
    this.repositoryName = 'sui-jian',
    HttpClient? client,
  }) : _client = client;

  /// GitHub 用户名。
  final String repositoryOwner;

  /// 仓库名。
  final String repositoryName;

  final HttpClient? _client;

  @override
  Future<UpdateCheckResult> checkForUpdate() async {
    final uri = Uri.parse(
      'https://api.github.com/repos/$repositoryOwner/$repositoryName/'
      'releases/latest',
    );

    final client = _client ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);

    try {
      final req = await client.getUrl(uri);
      req.headers
        ..set('Accept', 'application/vnd.github+json')
        ..set('User-Agent', 'SuiJian/${AppVersion.current.version}');

      final resp = await req.close();

      if (resp.statusCode == 404) {
        return UpdateCheckResult.failure(
          '仓库尚未发布任何版本',
        );
      }
      if (resp.statusCode != 200) {
        return UpdateCheckResult.failure(
          '服务器返回 ${resp.statusCode}',
        );
      }

      final body = await resp.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;

      final tag = (json['tag_name'] as String?) ?? '';
      final latest = tag.replaceFirst(RegExp(r'^v'), '');

      if (latest.isEmpty) {
        return UpdateCheckResult.failure('无法解析版本号');
      }

      final hasUpdate = _isNewer(latest, AppVersion.current.version);

      return UpdateCheckResult(
        hasUpdate: hasUpdate,
        latestVersion: latest,
        releaseUrl: json['html_url'] as String?,
        releaseNotes: json['body'] as String?,
      );
    } on SocketException {
      return UpdateCheckResult.failure('网络连接失败');
    } on HttpException {
      return UpdateCheckResult.failure('网络请求失败');
    } catch (e) {
      return UpdateCheckResult.failure('检查失败：$e');
    } finally {
      if (_client == null) client.close();
    }
  }

  /// 判断 [candidate] 是否比 [current] 新。
  ///
  /// 逐段比较数字。非数字段（如 `-beta`）按字符串比较。
  static bool _isNewer(String candidate, String current) {
    final a = candidate.split('.');
    final b = current.split('.');

    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? int.tryParse(a[i]) : null;
      final y = i < b.length ? int.tryParse(b[i]) : null;

      if (x == null || y == null) {
        // 有非数字段时退化为字符串比较
        return candidate.compareTo(current) > 0;
      }
      if (x != y) return x > y;
    }
    return false;
  }
}

/// 更新检查服务 Provider。
final updateServiceProvider = Provider<UpdateService>((ref) {
  return const GitHubUpdateService();
});

/// 更新检查的结果状态。
///
/// 用 [Notifier] 而非已移入 legacy 的 `StateProvider`。
final updateCheckProvider =
    NotifierProvider<UpdateCheckNotifier, AsyncValue<UpdateCheckResult>?>(
  UpdateCheckNotifier.new,
);

/// 更新检查的控制器。
class UpdateCheckNotifier extends Notifier<AsyncValue<UpdateCheckResult>?> {
  @override
  AsyncValue<UpdateCheckResult>? build() => null;

  /// 发起检查。
  Future<void> check() async {
    state = const AsyncValue.loading();
    final service = ref.read(updateServiceProvider);
    try {
      final result = await service.checkForUpdate();
      state = AsyncValue.data(result);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// 重置为未检查状态。
  void reset() {
    state = null;
  }
}
