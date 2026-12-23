import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import 'billing_service.dart';
import 'legal_sheet.dart';

/// Opens the sleek iOS-style LuminaCam Pro Paywall modal sheet.
Future<void> showPaywallSheet(BuildContext context, {String? reason}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PaywallSheet(reason: reason),
  );
}

class PaywallSheet extends ConsumerStatefulWidget {
  const PaywallSheet({super.key, this.reason});

  final String? reason;

  @override
  ConsumerState<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends ConsumerState<PaywallSheet> {
  SubscriptionPlan _selected = SubscriptionPlan.annual;
  bool _showGcashForm = false;
  bool _showTokenForm = false;
  final _gcashRefCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();

  static const _perks = [
    (CupertinoIcons.film, '12 Pro Cinema & Vintage LUTs (Portra, CineStill, X-Pro II)'),
    (CupertinoIcons.sparkles, '4K Ultra Clarity & Night Denoise Isolate Engine'),
    (CupertinoIcons.slider_horizontal_3, '6 Granular Natural Beauty Sliders'),
    (CupertinoIcons.cloud_upload, 'Cloud Recipe Sync across iOS, Android & Huawei'),
    (CupertinoIcons.checkmark_seal, 'Clean Uncompressed Exports — Zero Watermarks'),
  ];

  @override
  void dispose() {
    _gcashRefCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  String get _gcashAmount =>
      _selected == SubscriptionPlan.annual ? '₱1,399' : '₱229';

  Future<void> _copyGcashNumber() async {
    await Clipboard.setData(
      const ClipboardData(text: BillingNotifier.gcashNumber),
    );
    Haptic.medium();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('GCash number 09618128589 copied to clipboard!'),
        ),
      );
    }
  }

  Future<void> _openGcashApp() async {
    Haptic.tick();
    final gcashUri = Uri.parse('gcash://');
    if (await canLaunchUrl(gcashUri)) {
      await launchUrl(gcashUri, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(
        Uri.parse('https://play.google.com/store/apps/details?id=com.globe.gcash.android'),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final billing = ref.watch(billingProvider);
    final notifier = ref.read(billingProvider.notifier);
    final hasStore = notifier.hasLiveStoreBilling;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Glass(
          radius: 28,
          blur: 32,
          color: const Color(0xF00B0B0D),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: LColors.yellow,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'LUMINACAM PRO',
                        style: LText.caption.copyWith(
                          color: Colors.black,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(CupertinoIcons.xmark_circle_fill,
                          color: Colors.white54),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.reason ?? 'Unlock the Flagship Camera Studio',
                    style: LText.title.copyWith(fontSize: 23),
                  ),
                ),
                const SizedBox(height: 12),
                for (final perk in _perks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(perk.$1, color: LColors.yellow, size: 17),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(perk.$2,
                              style: LText.body.copyWith(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _PlanCard(
                        title: 'Annual',
                        price: hasStore ? billing.annualPrice : '₱1,399/yr',
                        badge: 'BEST VALUE',
                        subtitle: 'Save 48% • 3-Day Trial',
                        selected: _selected == SubscriptionPlan.annual,
                        onTap: () {
                          Haptic.tick();
                          setState(() => _selected = SubscriptionPlan.annual);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PlanCard(
                        title: 'Monthly',
                        price: hasStore ? billing.monthlyPrice : '₱229/mo',
                        subtitle: 'Cancel anytime',
                        selected: _selected == SubscriptionPlan.monthly,
                        onTap: () {
                          Haptic.tick();
                          setState(() => _selected = SubscriptionPlan.monthly);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // GCash Payment Panel (shown automatically when store billing
                // isn't configured yet, or toggled via "Pay with GCash")
                if (_showGcashForm || !hasStore) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0x1E007DFE),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0x88007DFE),
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF007DFE),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'GCASH EXPRESS',
                                style: LText.caption.copyWith(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Send $_gcashAmount',
                              style: LText.mono.copyWith(
                                color: LColors.yellow,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'GCash Number',
                                    style: LText.caption.copyWith(
                                      color: LColors.textDim,
                                      fontSize: 11,
                                    ),
                                  ),
                                  Text(
                                    BillingNotifier.gcashNumber,
                                    style: LText.title.copyWith(
                                      fontSize: 20,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white30),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                              ),
                              onPressed: _copyGcashNumber,
                              icon: const Icon(CupertinoIcons.doc_on_doc,
                                  size: 14),
                              label: const Text('Copy'),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF007DFE),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                              ),
                              onPressed: _openGcashApp,
                              child: const Text('Open'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _gcashRefCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: 'Enter GCash Reference No. (e.g. 9012345678901)',
                            hintStyle: LText.caption
                                .copyWith(color: Colors.white38),
                            filled: true,
                            fillColor: const Color(0x44000000),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: Colors.white24),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (billing.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      billing.errorMessage!,
                      style: LText.caption.copyWith(color: LColors.red),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF007DFE),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: billing.isLoading
                          ? null
                          : () async {
                              Haptic.medium();
                              final ok = await notifier.activateViaGcash(
                                plan: _selected,
                                referenceNumber: _gcashRefCtrl.text,
                              );
                              if (ok && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'GCash payment verified! LuminaCam Pro is now unlocked.'),
                                  ),
                                );
                                Navigator.of(context).pop();
                              }
                            },
                      child: billing.isLoading
                          ? const CupertinoActivityIndicator(
                              color: Colors.white)
                          : Text(
                              'Confirm GCash Payment & Unlock Pro',
                              style: LText.body.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ] else ...[
                  if (billing.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      billing.errorMessage!,
                      style: LText.caption.copyWith(color: LColors.red),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: LColors.yellow,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: billing.isLoading
                          ? null
                          : () async {
                              Haptic.medium();
                              final ok = await notifier.purchase(_selected);
                              if (ok && context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                      child: billing.isLoading
                          ? const CupertinoActivityIndicator(
                              color: Colors.black)
                          : Text(
                              _selected == SubscriptionPlan.annual
                                  ? 'Start 3-Day Free Trial'
                                  : 'Continue with Monthly',
                              style: LText.body.copyWith(
                                color: Colors.black,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF4DA3FF),
                        side: const BorderSide(color: Color(0x88007DFE)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Haptic.tick();
                        setState(() => _showGcashForm = true);
                      },
                      child: const Text('Or Pay via GCash (09618128589)'),
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                // Pro Unlock Token redemption section
                TextButton.icon(
                  onPressed: () {
                    Haptic.tick();
                    setState(() => _showTokenForm = !_showTokenForm);
                  },
                  icon: const Icon(CupertinoIcons.ticket,
                      size: 15, color: LColors.yellow),
                  label: Text(
                    _showTokenForm
                        ? 'Hide Pro Unlock Token'
                        : 'Have a Pro Unlock Token? Redeem Here',
                    style: LText.caption.copyWith(color: LColors.yellow),
                  ),
                ),
                if (_showTokenForm) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _tokenCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            hintText: 'LUMINA-PRO-XXXX-XXXX',
                            hintStyle: LText.caption
                                .copyWith(color: Colors.white38),
                            filled: true,
                            fillColor: const Color(0x44000000),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: Colors.white24),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: LColors.yellow,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 13),
                        ),
                        onPressed: billing.isLoading
                            ? null
                            : () async {
                                Haptic.medium();
                                final ok = await notifier
                                    .redeemUnlockToken(_tokenCtrl.text);
                                if (ok && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Token accepted! LuminaCam Pro unlocked.'),
                                    ),
                                  );
                                  Navigator.of(context).pop();
                                }
                              },
                        child: const Text('Unlock'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: billing.isLoading
                          ? null
                          : () async {
                              Haptic.tick();
                              final ok = await notifier.restorePurchases();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok
                                        ? 'Pro access restored!'
                                        : 'No active subscription found.'),
                                  ),
                                );
                                if (ok) Navigator.of(context).pop();
                              }
                            },
                      child: Text('Restore Purchases',
                          style: LText.caption.copyWith(color: Colors.white)),
                    ),
                    const Text('•', style: TextStyle(color: Colors.white38)),
                    TextButton(
                      onPressed: () {
                        Haptic.tick();
                        showLegalSheet(context, LegalDocType.privacy);
                      },
                      child: Text('Privacy Policy',
                          style:
                              LText.caption.copyWith(color: LColors.textDim)),
                    ),
                    const Text('•', style: TextStyle(color: Colors.white38)),
                    TextButton(
                      onPressed: () {
                        Haptic.tick();
                        showLegalSheet(context, LegalDocType.terms);
                      },
                      child: Text('Terms',
                          style:
                              LText.caption.copyWith(color: LColors.textDim)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String price;
  final String subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0x28FFD60A) : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? LColors.yellow : const Color(0x28FFFFFF),
            width: selected ? 1.8 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (badge != null)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: LColors.yellow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: LText.caption.copyWith(
                    color: Colors.black,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              )
            else
              const SizedBox(height: 18),
            Text(title, style: LText.caption.copyWith(color: LColors.textDim)),
            const SizedBox(height: 2),
            Text(price, style: LText.title.copyWith(fontSize: 18)),
            const SizedBox(height: 4),
            Text(subtitle,
                style: LText.caption
                    .copyWith(color: LColors.textDim, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
