# Flutter Gradle plugin already supplies its own consumer keep rules for io.flutter.*.
# Do not keep io.flutter.** broadly, as that forces R8 to retain optional Play Core
# deferred-component classes that are not bundled in standard apps.
-dontwarn com.google.android.play.core.**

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
