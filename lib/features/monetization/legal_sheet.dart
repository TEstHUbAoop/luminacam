import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum LegalDocType { privacy, terms }

/// Opens a built-in, always-available in-app Privacy Policy or Terms of Service
/// sheet so legal links always work offline and never 404.
Future<void> showLegalSheet(BuildContext context, LegalDocType type) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _LegalSheet(type: type),
  );
}

class _LegalSheet extends StatelessWidget {
  const _LegalSheet({required this.type});

  final LegalDocType type;

  @override
  Widget build(BuildContext context) {
    final isPrivacy = type == LegalDocType.privacy;
    final title = isPrivacy ? 'Privacy Policy' : 'Terms of Service';
    final sections = isPrivacy ? _privacySections : _termsSections;

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollCtrl) {
        return Glass(
          radius: 28,
          blur: 32,
          color: const Color(0xF50B0B0D),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(title, style: LText.title.copyWith(fontSize: 20)),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(CupertinoIcons.xmark_circle_fill,
                        color: Colors.white54),
                  ),
                ],
              ),
              const Divider(color: Colors.white12),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  children: [
                    Text(
                      'Last Updated: December 2026 • LuminaCam',
                      style: LText.caption.copyWith(color: LColors.yellow),
                    ),
                    const SizedBox(height: 14),
                    for (final s in sections) ...[
                      Text(
                        s.$1,
                        style: LText.body.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.$2,
                        style: LText.body.copyWith(
                          fontSize: 13.5,
                          color: Colors.white70,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

const _privacySections = [
  (
    '1. On-Device Photo & Video Processing',
    'All camera capture, Photographic Styles, 3D LUT rendering, Beauty frequency separation, Smart HDR clarity enhancement, and Portrait Bokeh depth effects run 100% locally on your device. LuminaCam never uploads your photos or videos to external servers.',
  ),
  (
    '2. Camera, Microphone & Photo Library Permissions',
    'LuminaCam requests Camera and Microphone access solely to capture photos and record videos, and Photo Library access solely to save your exported media directly to your Camera Roll.',
  ),
  (
    '3. Account & Custom Recipe Sync',
    'If you sign in and enable Cloud Recipes, only your account email and saved filter recipe parameters (style ID, tone/color values, LUT ID, intensity, and beauty slider settings) are stored securely with Row Level Security. You may delete your recipes or sign out at any time.',
  ),
  (
    '4. Subscriptions & Payments',
    'Purchases are processed via Apple App Store, Google Play, Huawei AppGallery, or verified GCash Express transfers (09618128589). LuminaCam does not store credit card numbers or banking credentials.',
  ),
  (
    '5. Contact',
    'For privacy requests or account deletion, contact support@luminacam.app.',
  ),
];

const _termsSections = [
  (
    '1. License & Usage',
    'LuminaCam grants you a personal, non-exclusive, revocable license to use the app to capture, edit, and export photos and videos. You retain 100% ownership and copyright of all media you create with LuminaCam.',
  ),
  (
    '2. LuminaCam Pro Subscription',
    'LuminaCam Pro unlocks 12 Pro Cinema & Vintage LUTs, 6 granular Beauty sliders, 4K Ultra Clarity & Night Denoise export, Cloud Recipe Sync, and clean uncompressed watermark-free exports.',
  ),
  (
    '3. Billing, Trials & Cancellation',
    'Store subscriptions (Monthly or Annual with 3-day free trial where offered) auto-renew unless cancelled at least 24 hours before the end of the current period in your Apple, Google Play, or Huawei AppGallery account settings. GCash Express passes activate immediately upon reference verification.',
  ),
  (
    '4. Restore Purchases',
    'You can restore an active LuminaCam Pro entitlement at any time using the "Restore Purchases" button inside the Pro Paywall.',
  ),
  (
    '5. Acceptable Use',
    'You agree not to reverse-engineer, redistribute, or resell the app binary or its proprietary LUT shaders. LuminaCam is provided "as is" without warranties beyond those required by applicable law.',
  ),
];
