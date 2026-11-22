package com.birthdaybook.birthday_book

import io.flutter.embedding.android.FlutterFragmentActivity

/**
 * 应用入口 Activity。
 *
 * ═══════════════════════════════════════════════════════════════
 *  为什么必须继承 FlutterFragmentActivity
 * ═══════════════════════════════════════════════════════════════
 *
 * `local_auth` 插件通过 AndroidX 的 `BiometricPrompt` 显示指纹/面容弹窗，
 * 而 `BiometricPrompt` 需要一个 `FragmentActivity` 来承载这个 Fragment。
 *
 * 如果继承 `FlutterActivity`（不是 FragmentActivity），
 * 生物识别弹窗会因为找不到 FragmentManager 而**一闪即逝**，
 * 系统直接返回 false —— 用户看到的现象就是「还没按就验证失败」。
 *
 * 这是 local_auth 的硬性要求，文档里写得很清楚，但很容易漏掉：
 * 用默认模板创建的项目就是 `FlutterActivity`。
 *
 * 排查耗时很久，因为没有任何异常抛出，只表现为「验证失败」。
 */
class MainActivity : FlutterFragmentActivity()
