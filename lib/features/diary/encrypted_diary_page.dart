/// 加密日记页。
///
/// 三种状态：
/// 1. **首次使用**：设置密码
/// 2. **已上锁**：输入密码解锁
/// 3. **已解锁**：显示日记列表
///
/// 设计见 `docs/06-加密日记设计.md` §5。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/app_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/database/encrypted_database.dart';
import '../../data/repositories/diary_repository.dart';
import '../../data/repositories/diary_unlock_service.dart';
import '../../data/services/biometric_service.dart';
import '../../data/services/secure_storage_service.dart';
import '../../domain/models/diary_entry.dart';
import '../../shared/widgets/app_icon.dart';
import '../../shared/widgets/app_widgets.dart';
import 'diary_editor_page.dart';
import 'diary_providers.dart';

/// 加密日记页。
class EncryptedDiaryPage extends ConsumerStatefulWidget {
  /// 创建页面。
  const EncryptedDiaryPage({super.key});

  @override
  ConsumerState<EncryptedDiaryPage> createState() => _EncryptedDiaryPageState();
}

class _EncryptedDiaryPageState extends ConsumerState<EncryptedDiaryPage>
    with WidgetsBindingObserver {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _unlocked = false;
  bool _needsSetup = true;
  String? _error;
  bool _busy = false;

  /// 初始化中（避免在判断出密码状态前就渲染设置界面）。
  bool _loading = true;

  /// 是否已启用生物识别。
  bool _biometricEnabled = false;

  /// 生物识别是否可用。
  bool _biometricAvailable = false;

  /// 本次已尝试过自动指纹解锁（避免反复弹窗）。
  bool _autoAttempted = false;

  /// 应用进入后台的时间点。
  ///
  /// 用于「后台超过 N 秒自动上锁」的判断：
  /// 快速切出去看一下通知再回来不应该立刻要求重新解锁，
  /// 那样体验很糟；但真正离开一段时间就必须锁。
  DateTime? _backgroundedAt;

  /// 切到后台多久后自动上锁。
  ///
  /// 从设置读取（默认 5 秒）。0 表示立即锁定。
  /// 用户可以按自己的安全偏好调整。
  Duration get _autoLockDelay {
    final seconds = ref.read(appPreferencesProvider).autoLockSeconds;
    return Duration(seconds: seconds);
  }

  /// 当前会话的主密钥（Base64）。
  ///
  /// **只在已解锁期间存在于内存**，用于「解锁后开启指纹」这个动作——
  /// 因为那时用户不再需要输入密码，无法重新派生密钥。
  /// 上锁时立即清空。
  String? _sessionKeyB64;

  final _lockController = DiaryLockController();

  @override
  void initState() {
    super.initState();
    // 注册生命周期监听：应用切到后台时自动上锁
    WidgetsBinding.instance.addObserver(this);
    _initAsync();
  }

  // ────────────────────────────────────────────────────────────
  //  生命周期：后台自动上锁
  // ────────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // 记录进入后台的时间，回到前台时判断是否超时
        _backgroundedAt ??= DateTime.now();

      case AppLifecycleState.resumed:
        _handleResumed();

      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  /// 回到前台：若离开超过阈值，立即上锁。
  void _handleResumed() {
    final leftAt = _backgroundedAt;
    _backgroundedAt = null;

    if (leftAt == null) return;
    if (!_unlocked) return;

    final away = DateTime.now().difference(leftAt);
    if (away < _autoLockDelay) return;

    // 超时：上锁并清空所有敏感状态
    _lockNow(silent: true);
  }

  /// 异步初始化：先确认是否已设过密码，再决定显示哪个界面。
  ///
  /// ⚠️ 这里必须 await initialize()。
  /// 早期版本直接读 repo.hasPassword，而那只是个内存布尔值、
  /// 初始为 false，导致每次重启都误判为「未设密码」，
  /// 用户重新设置时把旧加密库覆盖了。
  Future<void> _initAsync() async {
    final unlockService = ref.read(diaryUnlockServiceProvider);
    final repo = ref.read(encryptedDiaryRepositoryProvider);

    final hasPassword = await unlockService.initialize();

    if (!mounted) return;
    setState(() {
      _needsSetup = !hasPassword;
      _unlocked = repo.isUnlocked;
      _loading = false;
    });

    await _loadBiometricState();
  }

  /// 查询生物识别状态。
  Future<void> _loadBiometricState() async {
    final service = ref.read(biometricServiceProvider);
    final unlock = ref.read(diaryUnlockServiceProvider);

    final availability = await service.checkAvailability();
    final enabled = await unlock.isBiometricEnabled();

    if (!mounted) return;
    setState(() {
      _biometricAvailable = availability.isAvailable;
      _biometricEnabled = enabled && availability.isAvailable;
    });

    // 已启用且当前处于锁定状态 → 自动弹一次指纹
    if (_biometricEnabled && !_unlocked && !_autoAttempted) {
      _autoAttempted = true;
      await _unlockWithBiometric();
    }
  }

  @override
  void dispose() {
    // ⚠️ 必须移除，否则页面销毁后仍会收到生命周期回调，
    // 触发对已 dispose 的 State 调用 setState → 崩溃或内存泄漏。
    WidgetsBinding.instance.removeObserver(this);
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    return Scaffold(
      appBar: AppBar(
        leading: AppIconButton(
          assetPath: AppIcons.arrowLeft,
          semanticLabel: '返回',
          onPressed: () async {
            // 返回时自动上锁
            if (_unlocked) {
              await ref.read(diaryUnlockServiceProvider).lock();
            }
            if (context.mounted) Navigator.of(context).maybePop();
          },
        ),
        title: const Text('加密日记'),
        actions: [
          if (_unlocked && _biometricAvailable)
            AppIconButton(
              assetPath: AppIcons.fingerprint,
              semanticLabel: _biometricEnabled ? '关闭指纹解锁' : '开启指纹解锁',
              color: _biometricEnabled ? AppColors.primary : null,
              onPressed: _biometricEnabled
                  ? _disableBiometric
                  : _enableBiometricNow,
            ),
          if (_unlocked)
            AppIconButton(
              assetPath: AppIcons.lock,
              semanticLabel: '锁定',
              onPressed: _lockNow,
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _unlocked
          ? FloatingActionButton(
              onPressed: _openEditor,
              child: const AppIcon(
                AppIcons.plus,
                size: 24,
                color: AppColors.white,
                semanticLabel: '写加密日记',
              ),
            )
          : null,
    );
  }

  Widget _buildBody() {
    if (_unlocked) return _buildList();
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_needsSetup) return _buildSetup();
    return _buildUnlock();
  }

  // ── 首次设置密码 ────────────────────────────────────────────

  Widget _buildSetup() {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      children: [
        const SizedBox(height: AppSpacing.xxl),
        Center(
          child: AppIcon(
            AppIcons.lock,
            size: 56,
            color: AppColors.primary,
            semanticLabel: '加密',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          '设置日记密码',
          style: AppTextStyles.h2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '此密码用于加密你的日记',
          style: AppTextStyles.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxl),
        _buildPasswordField(_passwordController, '密码（至少 6 位）'),
        const SizedBox(height: AppSpacing.md),
        _buildPasswordField(_confirmController, '再输入一次'),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        ElevatedButton(
          onPressed: _busy ? null : _createPassword,
          child: Text(_busy ? '创建中' : '创建'),
        ),
        const SizedBox(height: AppSpacing.lg),
        _buildWarningCard(),
      ],
    );
  }

  /// 密码不可找回的警告。
  ///
  /// 这是本地加密的必然结果，必须让用户在设置前就知道。
  Widget _buildWarningCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.dangerLight,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.shield,
                size: 16,
                color: AppColors.danger,
                semanticLabel: '注意',
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '密码无法找回',
                style: AppTextStyles.bodyStrong.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '日记只保存在这台手机上，没有任何服务端备份。'
            '忘记密码意味着永久丢失所有加密日记。',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Future<void> _createPassword() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (password.length < 6) {
      setState(() => _error = '密码至少 6 位');
      return;
    }
    if (password != confirm) {
      setState(() => _error = '两次输入的密码不一致');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(diaryUnlockServiceProvider).setupPassword(password);
      if (!mounted) return;
      setState(() {
        _unlocked = true;
        _needsSetup = false;
        _busy = false;
      });

      // 密码创建成功后，询问是否启用指纹解锁。
      // 此时主密钥已在内存中，可以存入 secure storage。
      await _offerEnableBiometric(password);
    } on DatabaseAlreadyExistsException catch (e) {
      // ⚠️ 已有加密库：绝不能覆盖。
      // 切回解锁界面，并提示用户。
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _needsSetup = false;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '创建失败：$e';
        _busy = false;
      });
    }
  }

  // ── 解锁 ────────────────────────────────────────────────────

  Widget _buildUnlock() {
    final remaining = _lockController.remainingLockSeconds(DateTime.now());

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      children: [
        const SizedBox(height: AppSpacing.huge),
        Center(
          child: AppIcon(
            AppIcons.lock,
            size: 56,
            color: AppColors.primary,
            semanticLabel: '已加密',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          '输入密码解锁',
          style: AppTextStyles.h2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxl),
        _buildPasswordField(_passwordController, '密码', autofocus: true),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
        if (remaining > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '请等待 $remaining 秒后再试',
            style: AppTextStyles.label.copyWith(color: AppColors.danger),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        ElevatedButton(
          onPressed: (remaining > 0 || _busy) ? null : _unlock,
          child: _busy
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Text('正在解密'),
                  ],
                )
              : const Text('解锁'),
        ),
        // 解密期间说明耗时原因，避免用户以为卡死
        if (_busy) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '正在用你的密码派生密钥，这一步需要一点时间',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textTertiary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        // 已启用指纹时，提供一键指纹解锁
        if (_biometricEnabled) ...[
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: (remaining > 0 || _busy) ? null : _unlockWithBiometric,
              icon: const AppIcon(AppIcons.fingerprint, size: 18),
              label: const Text('用指纹解锁'),
            ),
          ),
        ] else if (_biometricAvailable) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            '可在解锁后于右上角开启指纹解锁',
            style: AppTextStyles.label.copyWith(
              color: AppColors.textDisabled,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _unlock() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = '请输入密码');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(diaryUnlockServiceProvider).unlock(password);
      _lockController.recordSuccess();

      // 缓存主密钥，供「本次会话内开启指纹」使用
      await _cacheSessionKey(password);

      if (!mounted) return;
      _passwordController.clear();
      setState(() {
        _unlocked = true;
        _busy = false;
      });
    } on WrongPasswordException {
      final lockedUntil = _lockController.recordFailure(DateTime.now());
      if (!mounted) return;
      setState(() {
        _error = lockedUntil != null
            ? '密码错误次数过多，已暂时锁定'
            : '密码错误';
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '解锁失败：$e';
        _busy = false;
      });
    }
  }

  // ── 生物识别 ────────────────────────────────────────────────

  /// 用指纹/面容解锁。
  Future<void> _unlockWithBiometric() async {
    final service = ref.read(biometricServiceProvider);
    final unlock = ref.read(diaryUnlockServiceProvider);

    setState(() => _busy = true);

    final result = await service.authenticate(
      reason: '验证身份以打开加密日记',
    );

    if (!mounted) return;

    if (result == BiometricResult.success) {
      final ok = await unlock.unlockWithSavedKey();
      if (!mounted) return;
      if (ok) {
        _lockController.recordSuccess();
        setState(() {
          _unlocked = true;
          _busy = false;
          _error = null;
        });
        return;
      }
      // 密钥失效（比如改过密码），关闭生物识别并提示
      await unlock.disableBiometric();
      if (!mounted) return;
      setState(() {
        _biometricEnabled = false;
        _busy = false;
        _error = '指纹数据已失效，请用密码解锁';
      });
      return;
    }

    setState(() {
      _busy = false;
      _error = switch (result) {
        BiometricResult.cancelled => null,
        BiometricResult.lockedOut => '指纹尝试次数过多，请用密码',
        BiometricResult.unavailable => '此设备暂不可用指纹',
        _ => '指纹验证失败，请用密码',
      };
    });
  }

  /// 密码创建成功后，询问是否启用指纹。
  Future<void> _offerEnableBiometric(String password) async {
    final service = ref.read(biometricServiceProvider);
    final availability = await service.checkAvailability();

    if (!mounted || !availability.isAvailable) return;

    final enable = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('启用指纹解锁？'),
        content: Text(
          '开启后可用指纹快速打开加密日记，不用每次输密码。\n\n'
          '${availability.message}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('暂不开启'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('启用'),
          ),
        ],
      ),
    );

    if (enable != true || !mounted) return;

    // 用当前密码重新派生一次主密钥，存到 secure storage。
    // 这是唯一会把密钥落盘的时机，且由用户显式同意。
    final unlock = ref.read(diaryUnlockServiceProvider);
    final saltB64 = await ref
        .read(secureStorageServiceProvider)
        .read(SecureKeys.diarySalt);
    if (saltB64 == null) return;

    final salt = KeyDerivation.decodeKey(saltB64);
    final key = await KeyDerivation.derive(password: password, salt: salt);
    await unlock.enableBiometric(KeyDerivation.encodeKey(key));

    if (!mounted) return;
    setState(() => _biometricEnabled = true);
  }

  /// 关闭指纹解锁。
  Future<void> _disableBiometric() async {
    await ref.read(diaryUnlockServiceProvider).disableBiometric();
    if (!mounted) return;
    setState(() => _biometricEnabled = false);
  }
  /// 上锁。
  ///
  /// [silent] 为 true 时不上提示（用于后台自动锁），
  /// 否则用户会看到莫名其妙的 SnackBar。
  Future<void> _lockNow({bool silent = false}) async {
    await ref.read(diaryUnlockServiceProvider).lock();
    _sessionKeyB64 = null; // 上锁即丢弃内存中的密钥
    _passwordController.clear();
    _confirmController.clear();
    // 允许重新尝试自动指纹
    _autoAttempted = false;

    if (!mounted) return;
    setState(() {
      _unlocked = false;
      _error = null;
      _busy = false;
    });

    if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已锁定')),
      );
    }
  }

  /// 由密码派生主密钥并缓存到内存。
  Future<void> _cacheSessionKey(String password) async {
    try {
      final saltB64 = await ref
          .read(secureStorageServiceProvider)
          .read(SecureKeys.diarySalt);
      if (saltB64 == null) return;
      final salt = KeyDerivation.decodeKey(saltB64);
      final key = await KeyDerivation.derive(password: password, salt: salt);
      _sessionKeyB64 = KeyDerivation.encodeKey(key);
    } catch (_) {
      // 缓存失败不影响解锁本身
    }
  }

  /// 解锁后开启指纹。
  ///
  /// 用已缓存的主密钥写入 secure storage，无需用户再输密码。
  Future<void> _enableBiometricNow() async {
    final keyB64 = _sessionKeyB64;
    if (keyB64 == null) {
      setState(() => _error = '请重新解锁后再开启指纹');
      return;
    }

    final service = ref.read(biometricServiceProvider);
    final availability = await service.checkAvailability();
    if (!mounted) return;

    if (!availability.isAvailable) {
      setState(() => _error = availability.message);
      return;
    }

    await ref.read(diaryUnlockServiceProvider).enableBiometric(keyB64);
    if (!mounted) return;
    setState(() => _biometricEnabled = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已开启指纹解锁')),
    );
  }

  // ── 已解锁：列表 ────────────────────────────────────────────

  Widget _buildList() {
    final repo = ref.watch(encryptedDiaryRepositoryProvider);

    return StreamBuilder<List<DiaryEntry>>(
      stream: repo.watchAll(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorState(message: '读取失败：${snapshot.error}');
        }
        if (!snapshot.hasData) return const LoadingState();

        final entries = snapshot.data!;
        if (entries.isEmpty) {
          return EmptyState(
            iconPath: AppIcons.notebook,
            title: '还没有加密日记',
            description: '这里的内容需要密码才能查看',
            actionLabel: '写一篇',
            onAction: _openEditor,
          );
        }

        // 与普通日记页一致的视觉：按日期分组 + 卡片
        final groups = <String, List<DiaryEntry>>{};
        for (final e in entries) {
          final key = _groupKeyOf(e.entryDate);
          groups.putIfAbsent(key, () => []).add(e);
        }
        final order = groups.keys.toList();

        return ListView.builder(
          padding: const EdgeInsets.only(
            bottom: AppSpacing.huge + AppSpacing.xxl,
          ),
          itemCount: order.length,
          itemBuilder: (context, index) {
            final key = order[index];
            final items = groups[key]!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Text(
                        key,
                        style: AppTextStyles.overline.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        '${items.length}',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textDisabled,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final entry in items)
                  _EncryptedTile(
                    entry: entry,
                    onTap: () => _openEditor(entry: entry),
                  ),
                const SizedBox(height: AppSpacing.sm),
              ],
            );
          },
        );
      },
    );
  }

  /// 分组标题（与普通日记页保持一致）。
  static String _groupKeyOf(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff < 7) return '$diff 天前';
    if (date.year == now.year) {
      return '${date.month} 月 ${date.day} 日';
    }
    return '${date.year} 年 ${date.month} 月';
  }

  Future<void> _openEditor({DiaryEntry? entry}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DiaryEditorPage(entry: entry, encrypted: true),
      ),
    );
    if (mounted) setState(() {});
  }

  // ── 通用 ────────────────────────────────────────────────────

  Widget _buildPasswordField(
    TextEditingController controller,
    String hint, {
    bool autofocus = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: true,
      autofocus: autofocus,
      style: AppTextStyles.body,
      decoration: InputDecoration(hintText: hint),
      onSubmitted: (_) {
        if (_needsSetup) {
          _createPassword();
        } else {
          _unlock();
        }
      },
    );
  }
}

/// 加密日记列表项。
///
/// 与普通日记页的卡片保持一致的视觉：
/// 左侧大号日期、右侧标题与摘要、浅色卡片底。
/// 但多一个锁图标，提醒用户这是已加密的内容。
class _EncryptedTile extends StatelessWidget {
  const _EncryptedTile({required this.entry, required this.onTap});

  final DiaryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 订阅主题变化，避免切换后仍显示旧配色
    AppColors.watch(context);
    final isToday = _isToday(entry.entryDate);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xxs,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 左侧日期
                SizedBox(
                  width: 44,
                  child: Column(
                    children: [
                      Text(
                        '${entry.entryDate.day}',
                        style: AppTextStyles.display.copyWith(
                          fontSize: 24,
                          color: isToday
                              ? AppColors.primary
                              : AppColors.ink,
                        ),
                      ),
                      Text(
                        '${entry.entryDate.month} 月',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textTertiary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                // 右侧内容
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.displayTitle,
                              style: AppTextStyles.bodyStrong,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          AppIcon(
                            AppIcons.lock,
                            size: 11,
                            color: AppColors.textTertiary,
                            semanticLabel: '已加密',
                          ),
                        ],
                      ),
                      if (entry.preview.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          entry.preview,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        _timeLabel(entry.entryDate),
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  static String _timeLabel(DateTime date) {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '周${weekdays[date.weekday - 1]} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}
