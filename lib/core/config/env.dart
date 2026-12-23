import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Build flavor flag. Pass `--dart-define=IS_HUAWEI_FLAVOR=true` for AppGallery.
const bool kIsHuaweiFlavor = bool.fromEnvironment('IS_HUAWEI_FLAVOR');

/// Typed access to `.env` values (loaded via flutter_dotenv).
class Env {
  Env._();

  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Missing .env: app still boots in offline / free mode.
    }
  }

  static String _get(String key) =>
      dotenv.isInitialized ? (dotenv.maybeGet(key)?.trim() ?? '') : '';

  static String get supabaseUrl => _get('SUPABASE_URL');
  static String get supabaseAnonKey => _get('SUPABASE_ANON_KEY');
  static String get revenueCatAppleKey => _get('REVENUECAT_APPLE_KEY');
  static String get revenueCatGoogleKey => _get('REVENUECAT_GOOGLE_KEY');
  static String get huaweiIapPublicKey => _get('HUAWEI_IAP_PUBLIC_KEY');

  /// Optional (Google Sign-In on Android/iOS). Not required by the spec, but
  /// google_sign_in v7 wants a server client id for Supabase id-token auth.
  static String get googleWebClientId => _get('GOOGLE_WEB_CLIENT_ID');
  static String get googleIosClientId => _get('GOOGLE_IOS_CLIENT_ID');

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('your-project');

  static const String deepLinkScheme = 'luminacam';
  static const String authCallback = 'luminacam://login-callback';
  static const String privacyUrl = 'https://luminacam.app/privacy';
  static const String termsUrl = 'https://luminacam.app/terms';
}
