import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "ph.pixel6.hinto_muna"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ph.pixel6.hinto_muna"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildFeatures {
        buildConfig = true
    }

    flavorDimensions += "distribution"
    productFlavors {
        create("play") {
            dimension = "distribution"
            buildConfigField("boolean", "ENABLE_FULL_ADBLOCK", "false")
            buildConfigField("boolean", "ENABLE_GHOST_APK_SCAN", "false")
            buildConfigField("boolean", "ENABLE_FULL_CALL_LOG", "false")
            buildConfigField("String", "DISTRIBUTION_CHANNEL", "\"play\"")
            buildConfigField("String", "SUPPORT_URL", "\"\"")
        }
        create("direct") {
            dimension = "distribution"
            buildConfigField("boolean", "ENABLE_FULL_ADBLOCK", "true")
            buildConfigField("boolean", "ENABLE_GHOST_APK_SCAN", "true")
            buildConfigField("boolean", "ENABLE_FULL_CALL_LOG", "true")
            buildConfigField("String", "DISTRIBUTION_CHANNEL", "\"direct\"")
            buildConfigField("String", "SUPPORT_URL", "\"https://buymeacoffee.com/b0urbon\"")
        }
    }

    androidResources {
        noCompress += listOf("tflite", "litertlm")
    }

    packaging {
        jniLibs {
            // Required for Android 15+/16+ 16 KB page-size native library alignment
            useLegacyPackaging = false
        }
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                val storeFilePath = keystoreProperties.getProperty("storeFile")?.trim().orEmpty()
                if (storeFilePath.isNotEmpty()) {
                    storeFile = rootProject.file(storeFilePath)
                }
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeType = keystoreProperties.getProperty("storeType") ?: "jks"
            }
        }
    }

    buildTypes {
        release {
            // Use android/key.properties upload keystore when configured for Play Store;
            // fall back to debug signing only for local non-Play test builds.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "Guardia: android/key.properties not found; using debug signing for local build. " +
                        "Configure android/key.properties before uploading to Google Play Console.",
                )
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    // On-device LiteRT-LM runtime (0.21.0) for downloadable local `.litertlm` chat & vision brains
    // (Gemma / Qwen); transitively ships `litert-ynnpack:2.5.0` (`org.tensorflow.lite.Interpreter`)
    // used by DeepfakeDetector (ScrollShield Stage-1 FP16, 16 KB page-size aligned).
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.21.0")
    // Bundled on-device ML Kit Face Detection for 1.55x caller face cropping during video calls
    implementation("com.google.mlkit:face-detection:16.1.7")
    testImplementation("junit:junit:4.13.2")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
