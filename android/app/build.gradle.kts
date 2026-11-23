import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}

val releaseStoreFilePath: String? =
    (keystoreProperties.getProperty("storeFile") ?: System.getenv("CERAH_KEYSTORE_PATH"))
        ?.trim()
        ?.takeIf { it.isNotEmpty() }
val releaseStorePassword: String? =
    (keystoreProperties.getProperty("storePassword") ?: System.getenv("CERAH_KEYSTORE_PASSWORD"))
        ?.trim()
        ?.takeIf { it.isNotEmpty() }
val releaseKeyAlias: String? =
    (keystoreProperties.getProperty("keyAlias") ?: System.getenv("CERAH_KEY_ALIAS"))
        ?.trim()
        ?.takeIf { it.isNotEmpty() }
val releaseKeyPassword: String? =
    (keystoreProperties.getProperty("keyPassword") ?: System.getenv("CERAH_KEY_PASSWORD"))
        ?.trim()
        ?.takeIf { it.isNotEmpty() }

val resolvedReleaseKeystoreFile = releaseStoreFilePath?.let { path ->
    val candidate = file(path)
    if (candidate.exists()) candidate else rootProject.file(path).takeIf { it.exists() }
}

val hasValidReleaseSigning =
    resolvedReleaseKeystoreFile != null &&
        releaseStorePassword != null &&
        releaseKeyAlias != null &&
        releaseKeyPassword != null

android {
    namespace = "com.araya.cerah"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.araya.cerah"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(21, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasValidReleaseSigning) {
            create("release") {
                storeFile = resolvedReleaseKeystoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasValidReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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

flutter {
    source = "../.."
}
