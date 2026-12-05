# Keep Flutter wrapper & native MethodChannel entrypoints intact during R8 shrinking
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.example.kaconnect.** { *; }
-keep class androidx.core.content.FileProvider { *; }
-dontwarn io.flutter.embedding.**
