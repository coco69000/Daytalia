# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# RevenueCat & Google Play Billing
-keep class com.revenuecat.purchases.** { *; }
-dontwarn com.revenuecat.purchases.**
-keep class com.android.billingclient.** { *; }
-dontwarn com.android.billingclient.**

# Firebase, App Check & Play Integrity
-keepattributes *Annotation*,InnerClasses,Signature,EnclosingMethod
-dontwarn javax.annotation.**
-keep class com.google.firebase.** { *; }
-keep class com.google.firebase.appcheck.** { *; }
-keep class com.google.android.play.core.integrity.** { *; }
-dontwarn com.google.android.play.core.integrity.**

# OneSignal Push Notifications
-keep class com.onesignal.** { *; }
-dontwarn com.onesignal.**

# Flutter Local Notifications & Gson reflection
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.** { *; }

# Google Play Services SMS User Consent API
-keep class com.google.android.gms.auth.api.phone.** { *; }
-keep class com.google.android.gms.internal.auth-api-phone.** { *; }
-keep class com.google.android.gms.common.api.** { *; }
-keepclassmembers class * implements android.os.Parcelable {
    static ** CREATOR;
}
-dontwarn com.google.android.gms.auth.api.phone.**
-dontwarn com.google.android.gms.internal.auth-api-phone.**

# Classes Flutter Deferred Components (non utilisées par l'app)
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
