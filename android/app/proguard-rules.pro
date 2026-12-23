# Hinto Muna R8 / ProGuard keep rules

# Keep Flutter engine & generated plugin registrant
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.google.firebase.** { *; }
-dontwarn io.flutter.embedding.**
-dontwarn com.google.firebase.**

# Keep Hinto Muna native classes (MainActivity, CallGuardService, DeepfakeDetector, SMS/MMS)
-keep class ph.pixel6.hinto_muna.** { *; }
-keep class androidx.core.content.FileProvider { *; }

# Keep TensorFlow Lite & ML Kit JNI / reflection classes from R8 stripping
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**
