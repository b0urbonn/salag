plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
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
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    androidResources {
        noCompress += "tflite"
    }

    buildTypes {
        release {
            // Debug signing keeps local `flutter build apk --release` runnable
            // until a release keystore is configured for Play Store publishing.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    // On-device ScrollShield Stage-1 FP16 deepfake detector (TFLITE_BUILTINS only, zero network)
    implementation("org.tensorflow:tensorflow-lite:2.16.1")
    // Bundled on-device ML Kit Face Detection for 1.55x caller face cropping during video calls
    implementation("com.google.mlkit:face-detection:16.1.7")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
