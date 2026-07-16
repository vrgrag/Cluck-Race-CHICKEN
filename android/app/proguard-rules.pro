# AppsFlyer / Firebase / WebView / secure storage — keep the plugin
# classes the reflection-heavy SDKs need.
-keep class com.appsflyer.** { *; }
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.plugin.** { *; }
-dontwarn com.appsflyer.**
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# flutter_local_notifications needs Gson TypeToken subclasses.
-keep class * extends com.google.gson.reflect.TypeToken { *; }
-keep class com.dexterous.** { *; }

# Third-party WebView cookie manager.
-keep class io.flutter.plugins.webviewflutter.** { *; }

# Kotlin metadata for AppCheck / Firebase.
-keep class kotlin.Metadata { *; }
