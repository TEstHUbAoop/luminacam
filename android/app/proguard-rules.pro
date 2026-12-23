# LuminaCam ProGuard / R8 Keep Rules

# CameraX & Camera2 (Android & Huawei)
-keep class androidx.camera.** { *; }
-keep interface androidx.camera.** { *; }
-keep class com.apparence.camerawesome.** { *; }

# Flutter Runtime Shaders & Engine
-keep class io.flutter.embedding.engine.renderer.** { *; }
-keep class io.flutter.view.** { *; }

# RevenueCat Purchases SDK
-keep class com.revenuecat.purchases.** { *; }

# Huawei AppGallery IAP (HMS-only flavor)
-keep class com.huawei.hms.iap.** { *; }
-keep class com.huawei.hms.flutter.iap.** { *; }
-dontwarn com.huawei.hms.**
-dontwarn com.google.android.gms.**
