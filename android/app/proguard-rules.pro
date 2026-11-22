# ═══════════════════════════════════════════════════════════════
#  ProGuard / R8 规则
# ═══════════════════════════════════════════════════════════════
#
# 混淆能显著缩小 APK，但会重命名类与方法。
# 以下类依赖「按名字反射查找」，必须保留原名，
# 否则运行时找不到类会直接崩溃。
#
# 排查提示：如果开启混淆后某个功能崩了，
# 先看崩溃堆栈里缺失的类名，在这个文件里加 -keep 规则。
# ═══════════════════════════════════════════════════════════════

# ── Flutter 引擎 ────────────────────────────────────────────────
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# ── flutter_local_notifications ─────────────────────────────────
# 通知接收器由 AndroidManifest 按类名声明，
# 混淆后名字变了系统就找不到，提醒会失效。
-keep class com.dexterous.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# ── workmanager ─────────────────────────────────────────────────
# 后台任务同样按类名由系统调度。
-keep class be.tramckrijte.workmanager.** { *; }

# ── local_auth（生物识别）────────────────────────────────────────
-keep class androidx.biometric.** { *; }

# ── flutter_image_compress ──────────────────────────────────────
-keep class com.fluttercandies.flutter_image_compress.** { *; }

# ── record（录音）────────────────────────────────────────────────
-keep class com.llfbandit.record.** { *; }

# ── just_audio（播放）────────────────────────────────────────────
-keep class com.ryanheise.just_audio.** { *; }

# ── file_picker ─────────────────────────────────────────────────
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# ── image_picker ────────────────────────────────────────────────
-keep class io.flutter.plugins.imagepicker.** { *; }

# ── shared_preferences / secure_storage ─────────────────────────
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# ── sqlite3 / drift ─────────────────────────────────────────────
# sqlite3 通过 JNI 调用原生库，方法名必须保留。
-keep class com.tekartik.sqflite.** { *; }
-keep class org.sqlite.** { *; }
-keepclasseswithmembernames class * {
    native <methods>;
}

# ── url_launcher ────────────────────────────────────────────────
-keep class io.flutter.plugins.urllauncher.** { *; }

# ── connectivity_plus ───────────────────────────────────────────
-keep class dev.fluttercommunity.plus.connectivity.** { *; }

# ── flutter_timezone ────────────────────────────────────────────
-keep class net.wolverinebeach.flutter_timezone.** { *; }

# ── 通用保底 ────────────────────────────────────────────────────
# 保留 Kotlin 元数据，避免反射取不到注解
-keepattributes *Annotation*, InnerClasses, Signature, EnclosingMethod
# 保留行号，让崩溃堆栈仍有行号信息
-keepattributes SourceFile,LineNumberTable
# 隐藏源文件名（体积略减，也不泄露内部结构）
-renamesourcefileattribute SourceFile

# 不因为找不到可选依赖而报错
-dontwarn org.slf4j.**
-dontwarn okhttp3.**
-dontwarn okio.**
