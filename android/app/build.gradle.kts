import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key, from android/key.properties (git-ignored, written by
// the owner — docs/RELEASING.md, "Android signing"). Never in the repository.
// Without it a release build falls back to the debug key so `flutter run
// --release` still works, but tool/build_android.ps1 refuses to make a
// release APK: an APK signed with another key can't update an installed
// Waraq, so the in-app updater would fail for everyone.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) FileInputStream(file).use { load(it) }
}
val hasReleaseKey = keyProperties.getProperty("storeFile") != null

android {
    namespace = "app.waraq.reader"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications schedules against java.time, which
        // does not exist below API 26. Desugaring back-ports it rather
        // than raising minSdk and dropping older devices — the readers
        // most likely to be on one are exactly the audience this app is
        // for.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.waraq.reader"
        // Update tests only (docs/RELEASING.md, "Testing an update"): a separate
        // app beside the real Waraq, so a test never touches its data.
        if (System.getenv("WARAQ_UPDATE_TEST") == "1") {
            applicationIdSuffix = ".updatetest"
        }
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "Waraq: android/key.properties not found — this release " +
                        "build is signed with the DEBUG key and can't update " +
                        "an installed Waraq. See docs/RELEASING.md.",
                )
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
