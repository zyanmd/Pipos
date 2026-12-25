import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.moko.app"
    compileSdk = 36
    buildToolsVersion = "36.0.0"
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.moko.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 35
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 10135: hanya bahasa yang benar-benar dipakai UI (id) + fallback (en).
        resourceConfigurations += listOf("en", "id")
    }

    signingConfigs {
        create("release") {
            val keyFile = keystoreProperties["storeFile"] as? String
            if (keyFile != null) {
                storeFile = file(keyFile).let { if (it.exists()) it else rootProject.file(keyFile) }
            }
            keyAlias = keystoreProperties["keyAlias"] as? String
            storePassword = keystoreProperties["storePassword"] as? String
            keyPassword = keystoreProperties["keyPassword"] as? String
        }
    }

    // 10135: native lib tidak diekstrak saat install (dimuat langsung dari APK).
    packaging {
        jniLibs {
            useLegacyPackaging = false
            pickFirsts += "**/libc++_shared.so"
        }
    }

    buildTypes {
        release {
            // R8 minification + resource shrinking AKTIF untuk release.
            // Kelas native/JNI yang harus dipertahankan diatur di
            // proguard-rules.pro; jangan matikan tanpa cek crash runtime.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            // Release TIDAK boleh diam-diam jatuh ke signing debug.
            // Validasi keras hanya saat task release/bundle diminta, supaya
            // build debug & analyze tetap jalan tanpa key.properties.
            val releaseTaskRequested = gradle.startParameter.taskNames.any { task ->
                val name = task.lowercase()
                name.contains("release") || name.endsWith("assemble") || name.endsWith("bundle")
            }
            if (releaseTaskRequested) {
                val requiredProps = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
                val missingProps = requiredProps.filter {
                    (keystoreProperties[it] as? String).isNullOrBlank()
                }
                val storeFilePath = keystoreProperties["storeFile"] as? String
                val storeFileExists = storeFilePath != null &&
                    (file(storeFilePath).exists() || rootProject.file(storeFilePath).exists())
                if (!keystorePropertiesFile.exists() || missingProps.isNotEmpty() || !storeFileExists) {
                    throw GradleException(
                        "Signing release tidak lengkap: pastikan android/key.properties ada, " +
                            "storeFile menunjuk file keystore yang ada, dan storePassword, " +
                            "keyAlias, keyPassword terisi." +
                            if (missingProps.isNotEmpty()) {
                                " Properti kosong: ${missingProps.joinToString()}."
                            } else {
                                ""
                            } +
                            if (!storeFileExists) " File storeFile tidak ditemukan." else ""
                    )
                }
            }
            signingConfig = signingConfigs.getByName("release")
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
    // Import the Firebase BoM
    implementation(platform("com.google.firebase:firebase-bom:34.19.0"))

    // Firebase Analytics (version managed by BoM)
    implementation("com.google.firebase:firebase-analytics")
}
