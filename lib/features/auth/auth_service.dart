import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../monetization/billing_service.dart';

class AuthStateModel {
  const AuthStateModel({
    this.user,
    this.localEmail,
    this.isLoading = false,
    this.errorMessage,
  });

  final User? user;
  final String? localEmail;
  final bool isLoading;
  final String? errorMessage;

  bool get isSignedIn => user != null || (localEmail?.isNotEmpty ?? false);
  String get displayEmail => user?.email ?? localEmail ?? 'Signed In';

  AuthStateModel copyWith({
    User? user,
    bool clearUser = false,
    String? localEmail,
    bool clearLocalEmail = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthStateModel(
      user: clearUser ? null : (user ?? this.user),
      localEmail: clearLocalEmail ? null : (localEmail ?? this.localEmail),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages Supabase Auth (Email/Password, Sign in with Apple, Google Sign-In
/// hidden on Huawei HMS builds) with an automatic Local Device Account fallback
/// when `.env` Supabase keys haven't been configured yet.
class AuthNotifier extends Notifier<AuthStateModel> {
  static const _kLocalEmail = 'lumina_local_account_email';

  StreamSubscription<AuthState>? _authSub;
  StreamSubscription<Uri>? _linkSub;
  bool _googleInitialized = false;

  SupabaseClient? get _client =>
      Env.hasSupabase ? Supabase.instance.client : null;

  @override
  AuthStateModel build() {
    ref.onDispose(() {
      _authSub?.cancel();
      _linkSub?.cancel();
    });

    _initDeepLinks();

    final client = _client;
    if (client == null) {
      Future.microtask(_restoreLocalAccount);
      return const AuthStateModel();
    }

    _authSub = client.auth.onAuthStateChange.listen((event) {
      final user = event.session?.user;
      state = state.copyWith(
        user: user,
        clearUser: user == null,
        isLoading: false,
      );
      ref
          .read(billingProvider.notifier)
          .syncUserId(user?.id, email: user?.email);
    });

    final current = client.auth.currentUser;
    if (current != null) {
      Future.microtask(() => ref
          .read(billingProvider.notifier)
          .syncUserId(current.id, email: current.email));
    }
    return AuthStateModel(user: current);
  }

  Future<void> _restoreLocalAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kLocalEmail);
    if (saved != null && saved.isNotEmpty) {
      state = state.copyWith(localEmail: saved);
    }
  }

  void _initDeepLinks() {
    final appLinks = AppLinks();
    _linkSub = appLinks.uriLinkStream.listen((uri) async {
      if (uri.scheme == Env.deepLinkScheme && _client != null) {
        try {
          await _client!.auth.getSessionFromUrl(uri);
        } catch (_) {}
      }
    });
  }

  Future<bool> signInWithEmail(String email, String password) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@')) {
      state = state.copyWith(errorMessage: 'Please enter a valid email address.');
      return false;
    }
    if (password.length < 4) {
      state = state.copyWith(
          errorMessage: 'Password must be at least 4 characters.');
      return false;
    }

    final client = _client;
    if (client == null) {
      // Seamless local device account fallback so the app works immediately.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLocalEmail, trimmed);
      state = state.copyWith(
        localEmail: trimmed,
        isLoading: false,
        clearError: true,
      );
      return true;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await client.auth.signInWithPassword(email: trimmed, password: password);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> signUpWithEmail(String email, String password) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@')) {
      state = state.copyWith(errorMessage: 'Please enter a valid email address.');
      return false;
    }
    if (password.length < 4) {
      state = state.copyWith(
          errorMessage: 'Password must be at least 4 characters.');
      return false;
    }

    final client = _client;
    if (client == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLocalEmail, trimmed);
      state = state.copyWith(
        localEmail: trimmed,
        isLoading: false,
        clearError: true,
      );
      return true;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await client.auth.signUp(
        email: trimmed,
        password: password,
        emailRedirectTo: Env.authCallback,
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  /// Sign in with Apple (mandatory for Apple App Store).
  Future<bool> signInWithApple() async {
    final client = _client;
    if (client == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLocalEmail, 'apple-user@luminacam.local');
      state = state.copyWith(
          localEmail: 'apple-user@luminacam.local', clearError: true);
      return true;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final rawNonce = client.auth.generateRawNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );
      final idToken = credential.identityToken;
      if (idToken == null) {
        throw StateError('Apple Sign-In did not return an identity token.');
      }
      await client.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  /// Google Sign-In (disabled/hidden when built with `IS_HUAWEI_FLAVOR=true`).
  Future<bool> signInWithGoogle() async {
    if (kIsHuaweiFlavor) {
      state = state.copyWith(
          errorMessage: 'Google Sign-In is disabled on Huawei HMS builds.');
      return false;
    }
    final client = _client;
    if (client == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLocalEmail, 'google-user@luminacam.local');
      state = state.copyWith(
          localEmail: 'google-user@luminacam.local', clearError: true);
      return true;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize(
          clientId: Platform.isIOS && Env.googleIosClientId.isNotEmpty
              ? Env.googleIosClientId
              : null,
          serverClientId: Env.googleWebClientId.isNotEmpty
              ? Env.googleWebClientId
              : null,
        );
        _googleInitialized = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw StateError('Google Sign-In did not return an ID token.');
      }
      await client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> signOut() async {
    await _client?.auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLocalEmail);
    state = state.copyWith(
      clearUser: true,
      clearLocalEmail: true,
      clearError: true,
    );
  }
}

final authProvider =
    NotifierProvider<AuthNotifier, AuthStateModel>(AuthNotifier.new);
