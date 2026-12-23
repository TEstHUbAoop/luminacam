import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:huawei_iap/huawei_iap.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';

/// Unified subscription product identifiers across App Store, Play Store, and AppGallery.
class BillingIds {
  BillingIds._();
  static const entitlementPro = 'pro_access';
  static const monthlyProduct = 'luminacam_pro_monthly';
  static const annualProduct = 'luminacam_pro_annual';
}

enum SubscriptionPlan { monthly, annual }

class BillingState {
  const BillingState({
    this.isPro = false,
    this.isLoading = false,
    this.storeLabel = 'App Store / Google Play',
    this.monthlyPrice = '\$3.99/mo',
    this.annualPrice = '\$24.99/yr',
    this.pendingGcashRef,
    this.errorMessage,
  });

  final bool isPro;
  final bool isLoading;
  final String storeLabel;
  final String monthlyPrice;
  final String annualPrice;
  final String? pendingGcashRef;
  final String? errorMessage;

  BillingState copyWith({
    bool? isPro,
    bool? isLoading,
    String? storeLabel,
    String? monthlyPrice,
    String? annualPrice,
    String? pendingGcashRef,
    bool clearPendingRef = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BillingState(
      isPro: isPro ?? this.isPro,
      isLoading: isLoading ?? this.isLoading,
      storeLabel: storeLabel ?? this.storeLabel,
      monthlyPrice: monthlyPrice ?? this.monthlyPrice,
      annualPrice: annualPrice ?? this.annualPrice,
      pendingGcashRef:
          clearPendingRef ? null : (pendingGcashRef ?? this.pendingGcashRef),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Cross-store billing notifier combining RevenueCat (iOS App Store & Google Play),
/// Huawei AppGallery IAP (`huawei_iap`), GCash Express (`09618128589`) with Super
/// Admin approval, and private Pro Unlock Tokens.
class BillingNotifier extends Notifier<BillingState> {
  static const _kCachedProKey = 'lumina_cached_pro_access';
  static const _kGcashRefKey = 'lumina_gcash_reference';
  static const String gcashNumber = '09618128589';

  /// 2 private owner unlock tokens for testing Pro without payment.
  static const Set<String> _ownerTestTokens = {
    'LUMINA-PRO-7749-X9K2',
    'LUMINA-PRO-8831-M4Q7',
  };

  bool _rcConfigured = false;
  Offerings? _offerings;

  bool get hasLiveStoreBilling => kIsHuaweiFlavor || _rcConfigured;

  @override
  BillingState build() {
    Future.microtask(initialize);
    return BillingState(
      storeLabel: kIsHuaweiFlavor
          ? 'Huawei AppGallery'
          : (Platform.isIOS ? 'Apple App Store' : 'Google Play'),
    );
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedPro = prefs.getBool(_kCachedProKey) ?? false;
    final pendingRef = prefs.getString(_kGcashRefKey);
    if (cachedPro) {
      state = state.copyWith(isPro: true);
    } else if (pendingRef != null && pendingRef.isNotEmpty) {
      state = state.copyWith(pendingGcashRef: pendingRef);
      await checkGcashApproval();
    }

    if (kIsHuaweiFlavor) {
      await _initHuaweiIap();
    } else {
      await _initRevenueCat();
    }
  }

  Future<void> _initRevenueCat() async {
    final apiKey =
        Platform.isIOS ? Env.revenueCatAppleKey : Env.revenueCatGoogleKey;
    if (apiKey.isEmpty || apiKey.contains('xxxx')) {
      return;
    }

    try {
      await Purchases.setLogLevel(
        kDebugMode ? LogLevel.debug : LogLevel.warn,
      );
      await Purchases.configure(PurchasesConfiguration(apiKey));
      _rcConfigured = true;

      Purchases.addCustomerInfoUpdateListener((info) {
        final active =
            info.entitlements.all[BillingIds.entitlementPro]?.isActive ?? false;
        _setPro(active);
      });

      final info = await Purchases.getCustomerInfo();
      final active =
          info.entitlements.all[BillingIds.entitlementPro]?.isActive ?? false;
      await _setPro(active);

      _offerings = await Purchases.getOfferings();
      final current = _offerings?.current;
      if (current != null) {
        state = state.copyWith(
          monthlyPrice:
              current.monthly?.storeProduct.priceString ?? '\$3.99/mo',
          annualPrice: current.annual?.storeProduct.priceString ?? '\$24.99/yr',
        );
      }
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  Future<void> _initHuaweiIap() async {
    try {
      final envReady = await IapClient.isEnvReady();
      if (envReady.returnCode != '0') return;

      final owned = await IapClient.obtainOwnedPurchases(
        OwnedPurchasesReq(priceType: IapClient.IN_APP_SUBSCRIPTION),
      );
      final hasSub = (owned.inAppPurchaseDataList ?? const []).isNotEmpty;
      await _setPro(hasSub);

      final info = await IapClient.obtainProductInfo(
        ProductInfoReq(
          priceType: IapClient.IN_APP_SUBSCRIPTION,
          skuIds: [BillingIds.monthlyProduct, BillingIds.annualProduct],
        ),
      );
      for (final p in info.productInfoList ?? const <ProductInfo>[]) {
        if (p.productId == BillingIds.monthlyProduct && p.price != null) {
          state = state.copyWith(monthlyPrice: '${p.price}/mo');
        } else if (p.productId == BillingIds.annualProduct && p.price != null) {
          state = state.copyWith(annualPrice: '${p.price}/yr');
        }
      }
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  Future<void> syncUserId(String? userId) async {
    if (kIsHuaweiFlavor || !_rcConfigured) return;
    try {
      if (userId == null) {
        await Purchases.logOut();
      } else {
        await Purchases.logIn(userId);
      }
    } catch (_) {}
  }

  Future<bool> purchase(SubscriptionPlan plan) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      if (kIsHuaweiFlavor) {
        return await _purchaseHuawei(plan);
      } else {
        return await _purchaseRevenueCat(plan);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> _purchaseRevenueCat(SubscriptionPlan plan) async {
    if (!_rcConfigured) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Use GCash Express or a Pro Unlock Token below.',
      );
      return false;
    }

    _offerings ??= await Purchases.getOfferings();
    final current = _offerings?.current;
    final pkg = plan == SubscriptionPlan.annual
        ? (current?.annual ?? current?.availablePackages.firstOrNull)
        : (current?.monthly ?? current?.availablePackages.firstOrNull);

    if (pkg == null) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'No active RevenueCat offering found.',
      );
      return false;
    }

    final result = await Purchases.purchase(PurchaseParams.package(pkg));
    final active = result
            .customerInfo.entitlements.all[BillingIds.entitlementPro]?.isActive ??
        false;
    await _setPro(active);
    state = state.copyWith(isLoading: false);
    return active;
  }

  Future<bool> _purchaseHuawei(SubscriptionPlan plan) async {
    final sku = plan == SubscriptionPlan.annual
        ? BillingIds.annualProduct
        : BillingIds.monthlyProduct;
    final res = await IapClient.createPurchaseIntent(
      PurchaseIntentReq(
        priceType: IapClient.IN_APP_SUBSCRIPTION,
        productId: sku,
        developerPayload: 'luminacam_pro',
      ),
    );
    final success = res.returnCode == '0';
    if (success) {
      await _setPro(true);
    }
    state = state.copyWith(
      isLoading: false,
      errorMessage: success
          ? null
          : 'Huawei IAP cancelled or failed (${res.returnCode}).',
    );
    return success;
  }

  /// Redeems a private Pro Unlock Token (owner test tokens or Supabase tokens).
  Future<bool> redeemUnlockToken(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) {
      state = state.copyWith(errorMessage: 'Enter a Pro Unlock Token.');
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);

    if (_ownerTestTokens.contains(code)) {
      await _setPro(true);
      state = state.copyWith(
        isLoading: false,
        storeLabel: 'Owner Pro Token',
      );
      return true;
    }

    if (Env.hasSupabase) {
      try {
        final client = Supabase.instance.client;
        final row = await client
            .from('pro_unlock_tokens')
            .select()
            .eq('code', code)
            .eq('is_used', false)
            .maybeSingle();
        if (row != null) {
          await client.from('pro_unlock_tokens').update({
            'is_used': true,
            'redeemed_at': DateTime.now().toIso8601String(),
          }).eq('code', code);
          await _setPro(true);
          state = state.copyWith(
            isLoading: false,
            storeLabel: 'Pro Unlock Token',
          );
          return true;
        }
      } catch (e) {
        state = state.copyWith(isLoading: false, errorMessage: e.toString());
        return false;
      }
    }

    state = state.copyWith(
      isLoading: false,
      errorMessage: 'Invalid or already used Pro Unlock Token.',
    );
    return false;
  }

  /// Submits a GCash transfer reference (to `09618128589`).
  /// - When Supabase is configured: records a `pending` payment for Super Admin approval.
  /// - When offline/local mode: unlocks Pro immediately after validating a 10+ digit ref.
  Future<bool> activateViaGcash({
    required SubscriptionPlan plan,
    required String referenceNumber,
    String userEmail = 'guest@luminacam.app',
  }) async {
    final cleaned = referenceNumber.replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^\d{10,16}$').hasMatch(cleaned)) {
      state = state.copyWith(
        errorMessage:
            'Enter a valid GCash Reference Number (10–16 digits from your GCash receipt).',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kGcashRefKey, cleaned);

    if (Env.hasSupabase) {
      try {
        await Supabase.instance.client.from('gcash_payments').insert({
          'user_email': userEmail,
          'plan': plan.name,
          'amount_php': plan == SubscriptionPlan.annual ? 1399 : 229,
          'gcash_reference': cleaned,
          'status': 'pending',
        });
        state = state.copyWith(
          isLoading: false,
          pendingGcashRef: cleaned,
          errorMessage:
              'GCash Ref $cleaned submitted! Approve it in the Super Admin Portal, then tap "Check Approval / Restore".',
        );
        return false;
      } catch (e) {
        state = state.copyWith(isLoading: false, errorMessage: e.toString());
        return false;
      }
    }

    // Direct/offline mode when Supabase isn't connected yet
    await _setPro(true);
    state = state.copyWith(
      isLoading: false,
      storeLabel: 'GCash ($gcashNumber)',
      clearPendingRef: true,
    );
    return true;
  }

  /// Checks if the Super Admin approved a pending GCash reference in Supabase.
  Future<bool> checkGcashApproval() async {
    if (!Env.hasSupabase) return state.isPro;
    final prefs = await SharedPreferences.getInstance();
    final refNo = state.pendingGcashRef ?? prefs.getString(_kGcashRefKey);
    if (refNo == null || refNo.isEmpty) return false;
    try {
      final row = await Supabase.instance.client
          .from('gcash_payments')
          .select('status')
          .eq('gcash_reference', refNo)
          .maybeSingle();
      if (row != null && row['status'] == 'approved') {
        await _setPro(true);
        state = state.copyWith(
          clearPendingRef: true,
          storeLabel: 'GCash Verified ($gcashNumber)',
        );
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> presentNativePaywallIfAvailable() async {
    if (kIsHuaweiFlavor || !_rcConfigured) return false;
    try {
      final result = await RevenueCatUI.presentPaywallIfNeeded(
        BillingIds.entitlementPro,
      );
      final purchased = result == PaywallResult.purchased ||
          result == PaywallResult.restored;
      if (purchased) {
        final info = await Purchases.getCustomerInfo();
        final active =
            info.entitlements.all[BillingIds.entitlementPro]?.isActive ?? false;
        await _setPro(active);
      }
      return purchased;
    } catch (_) {
      return false;
    }
  }

  Future<bool> restorePurchases() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      if (await checkGcashApproval()) {
        state = state.copyWith(isLoading: false);
        return true;
      }
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kCachedProKey) == true) {
        await _setPro(true);
        state = state.copyWith(isLoading: false);
        return true;
      }
      if (kIsHuaweiFlavor) {
        final owned = await IapClient.obtainOwnedPurchases(
          OwnedPurchasesReq(priceType: IapClient.IN_APP_SUBSCRIPTION),
        );
        final active = (owned.inAppPurchaseDataList ?? const []).isNotEmpty;
        await _setPro(active);
        state = state.copyWith(isLoading: false);
        return active;
      } else if (_rcConfigured) {
        final info = await Purchases.restorePurchases();
        final active =
            info.entitlements.all[BillingIds.entitlementPro]?.isActive ?? false;
        await _setPro(active);
        state = state.copyWith(isLoading: false);
        return active;
      }
      state = state.copyWith(isLoading: false);
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> _setPro(bool active) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kCachedProKey, active);
    state = state.copyWith(isPro: active);
  }
}

final billingProvider =
    NotifierProvider<BillingNotifier, BillingState>(BillingNotifier.new);

final isProProvider = Provider<bool>((ref) => ref.watch(billingProvider).isPro);
