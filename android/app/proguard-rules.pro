# flutter_local_notifications stores scheduled notifications with Gson.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.dexterous.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# Payment SDK loads classes by name.
-keep class in.juspay.** { *; }
-dontwarn in.juspay.**
