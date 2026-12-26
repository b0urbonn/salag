# Guardia R8 / ProGuard keep rules

# Keep Flutter engine & generated plugin registrant
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Keep Android manifest entry points only (no blanket wildcard on ph.pixel6.hinto_muna.**
# so R8 can cleanly tree-shake Direct-only code paths out of playRelease DEX).
-keep class ph.pixel6.hinto_muna.MainActivity { <init>(...); }
-keep class ph.pixel6.hinto_muna.CallGuardService { <init>(...); }
-keep class ph.pixel6.hinto_muna.GuardiaBubbleService { <init>(...); }
-keep class ph.pixel6.hinto_muna.GuardiaProjectionConsentActivity { <init>(...); }
-keep class ph.pixel6.hinto_muna.GuardiaWebGuardVpnService { <init>(...); }
-keep class ph.pixel6.hinto_muna.GuardiaCallScreeningService { <init>(...); }
-keep class ph.pixel6.hinto_muna.SmsReceiver { <init>(...); }
-keep class ph.pixel6.hinto_muna.MmsReceiver { <init>(...); }
-keep class ph.pixel6.hinto_muna.HeadlessSmsSendService { <init>(...); }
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
