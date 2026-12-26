# Guardia R8 / ProGuard keep rules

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

# Keep Guardia native classes (MainActivity, CallGuardService, GuardiaWebGuardVpnService, DeepfakeDetector, GuardiaLlmEngine, SMS/MMS)
-keep class ph.pixel6.hinto_muna.** { *; }
-keep class ph.pixel6.hinto_muna.GuardiaWebGuardVpnService { *; }
-keep class ph.pixel6.hinto_muna.GuardiaWebGuardVpnService$* { *; }
-keep class androidx.core.content.FileProvider { *; }

# Keep LiteRT / LiteRT-LM / TensorFlow Lite & ML Kit JNI / reflection classes from R8 stripping
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
-keep class com.google.ai.edge.litert.** { *; }
-dontwarn com.google.ai.edge.litert.**
-keep class com.google.ai.edge.litertlm.** { *; }
-dontwarn com.google.ai.edge.litertlm.**
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# Required by litertlm-android:0.21.0 (ships no consumer ProGuard rules; uses Gson & Kotlin reflection)
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-keep class kotlin.Metadata { *; }
-keep class com.google.gson.** { *; }
-dontwarn com.google.gson.**
