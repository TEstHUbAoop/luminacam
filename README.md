# LuminaCam

Flagship iPhone-style Camera, Apple Photographic Styles, 33×33×33 Procedural 3D LUTs, Frequency-Separation Beauty Engine, Isolate Smart HDR + Portrait Bokeh Studio, Supabase Auth/Cloud Recipes, and Cross-Store Subscriptions (Apple App Store, Google Play, Huawei AppGallery HMS-only).

## 1. Environment Setup
1. Open `.env` (already gitignored) and fill in your real keys:
   - `SUPABASE_URL` & `SUPABASE_ANON_KEY`
   - `REVENUECAT_APPLE_KEY` & `REVENUECAT_GOOGLE_KEY`
   - `HUAWEI_IAP_PUBLIC_KEY`
   - Optional: `GOOGLE_WEB_CLIENT_ID` & `GOOGLE_IOS_CLIENT_ID` (for Google Sign-In on Play/iOS)
2. In Supabase SQL Editor, run `supabase/migrations/001_user_presets.sql`.
3. In Supabase → Authentication → URL Configuration, add `luminacam://login-callback` as an allowed Redirect URL.

## 2. Store Signing Setup
- **Android / Huawei**: Copy `android/key.properties.example` → `android/key.properties` and point `storeFile` to your `.jks` upload keystore. For Huawei AppGallery, place your AppGallery Connect `agconnect-services.json` in `android/app/src/huawei/`.
- **iOS**: Open `ios/Runner.xcworkspace` in Xcode, select your Team, enable the **Sign in with Apple** capability (entitlement already configured in `ios/Runner/Runner.entitlements`), and run `pod install` inside `ios/`.

## 3. Release Build Commands
```bash
# Apple App Store (macOS)
flutter build ipa --release

# Google Play Store
flutter build appbundle --flavor play --release

# Huawei AppGallery (HMS-only, no Google Play Services)
flutter build apk --flavor huawei --dart-define=IS_HUAWEI_FLAVOR=true --release
```
