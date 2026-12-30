# Flutter & Android embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep NextEp MainActivity & flavor updater bridge
-keep class com.femag.nextep.** { *; }

# Keep Gson / scheduled notification models (flutter_local_notifications)
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }

# Keep Google Sign-In / Credential Manager classes
-keep class com.google.android.gms.** { *; }
-keep class androidx.credentials.** { *; }
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
