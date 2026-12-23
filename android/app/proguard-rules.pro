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

# Keep MainActivity and AndroidX FileProvider
-keep class ph.pixel6.hinto_muna.MainActivity { *; }
-keep class androidx.core.content.FileProvider { *; }
