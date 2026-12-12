# Flutter embedding and plugins. Library consumer rules still apply.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Launcher activity hosts the hardening method channel.
-keep class com.codefest.clockme.MainActivity { *; }

# flutter_secure_storage uses a small reflection/JNI surface.
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Deferred-components references that are absent unless Play split install is used.
-dontwarn com.google.android.play.core.**
