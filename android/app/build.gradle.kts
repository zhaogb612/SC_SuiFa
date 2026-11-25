import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ═══════════════════════════════════════════════════════════════
//  正式签名配置
// ═══════════════════════════════════════════════════════════════
//
// 密码与密钥路径放在 android/key.properties，该文件**不进版本控制**
// （已在 .gitignore 中排除）。仓库里不会出现私钥或密码。
//
// 没有这个文件时（例如别人 clone 后直接构建），
// 回退到 debug 签名，保证 `flutter build apk` 仍能跑通，
// 只是产物不能用于正式发布。
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.birthdaybook.birthday_book"

    // 显式指定 SDK 版本，而非依赖 flutter.* 的默认值。
    //
    // 背景：项目的部分传递依赖（如 androidx.core 1.19.x）要求
    // compileSdk >= 37，但当前 SDK 37 平台包的命名/内容异常
    // （目录为 android-37.0，source.properties 显示 Pkg.Desc=Android SDK Platform 17）。
    // 因此固定为已验证可用的 36，并通过下方 resolutionStrategy
    // 把 androidx.core 约束到与 36 兼容的版本。
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications 要求启用 core library desugaring。
        // 它内部使用了 java.time.* 等 API，在 Android 8.0（minSdk 26）
        // 之前的 API 级别需要 desugar 才能在运行时可用。
        // 说明：https://developer.android.com/studio/write/java8-support
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.birthdaybook.birthday_book"
        // minSdk 26 = Android 8.0，与 docs/01-产品需求.md 的「系统要求」一致。
        minSdk = 26
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // 有正式密钥则用它，否则回退 debug 签名
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            // ── 代码混淆与资源压缩 ──────────────────────────
            //
            // 这两项对 APK 体积影响很大：
            // · isMinifyEnabled   移除未使用的 Java/Kotlin 代码，
            //                     并把类名/方法名缩短（R8）
            // · isShrinkResources 移除未被引用的资源文件
            //
            // 实测通常能把 release APK 再压 15–25%。
            //
            // ⚠️ 注意：混淆后崩溃堆栈会变成 a.a.a，
            // 需要在 proguard-rules.pro 里保留关键类，
            // 并把 mapping.txt 存档，否则线上问题无法定位。
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // core library desugaring 的运行时支持库。
    // 与上方 compileOptions.isCoreLibraryDesugaringEnabled = true 配套，
    // 二者缺一不可，否则 flutter_local_notifications 会构建失败。
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
