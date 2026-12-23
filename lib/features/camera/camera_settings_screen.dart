import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../monetization/billing_service.dart';
import '../monetization/legal_sheet.dart';
import '../monetization/paywall_sheet.dart';
import 'camera_settings_provider.dart';

/// iPhone-style Camera Settings screen.
class CameraSettingsScreen extends ConsumerWidget {
  const CameraSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(cameraSettingsProvider);
    final notifier = ref.read(cameraSettingsProvider.notifier);
    final isPro = ref.watch(isProProvider);
    final billing = ref.watch(billingProvider);

    return Scaffold(
      backgroundColor: LColors.black,
      appBar: AppBar(
        backgroundColor: LColors.black,
        title: Text('Camera Settings', style: LText.title.copyWith(fontSize: 18)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Pro status banner
          GestureDetector(
            onTap: () {
              if (!isPro) showPaywallSheet(context);
            },
            child: Glass(
              radius: 20,
              padding: const EdgeInsets.all(16),
              color: isPro ? const Color(0x28FFD60A) : const Color(0x18FFFFFF),
              child: Row(
                children: [
                  Icon(
                    isPro ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.sparkles,
                    color: LColors.yellow,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPro ? 'LuminaCam Pro Active' : 'Upgrade to LuminaCam Pro',
                          style: LText.body.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          isPro
                              ? 'Unlocked via ${billing.storeLabel}'
                              : 'Unlock 12 Pro LUTs, 4K Ultra Clarity & Zero Watermarks',
                          style: LText.caption.copyWith(color: LColors.textDim),
                        ),
                      ],
                    ),
                  ),
                  if (!isPro)
                    const Icon(CupertinoIcons.chevron_right,
                        color: Colors.white54, size: 18),
                ],
              ),
            ),
          ),

          const _SectionHeader('COMPOSITION'),
          _SettingsGroup(
            children: [
              _SwitchRow(
                icon: CupertinoIcons.grid,
                title: 'Rule-of-Thirds Grid',
                subtitle: 'Show 3×3 alignment guides in viewfinder',
                value: settings.showGrid,
                onChanged: (v) {
                  Haptic.tick();
                  notifier.setShowGrid(v);
                },
              ),
              _SwitchRow(
                icon: CupertinoIcons.compass,
                title: 'Electronic Spirit Level',
                subtitle: 'Turns yellow when horizon is level',
                value: settings.showLevel,
                onChanged: (v) {
                  Haptic.tick();
                  notifier.setShowLevel(v);
                },
              ),
              _SwitchRow(
                icon: CupertinoIcons.arrow_left_right_square,
                title: 'Mirror Front Camera',
                subtitle: 'Save selfies mirrored just like the viewfinder',
                value: settings.mirrorFrontCamera,
                onChanged: (v) {
                  Haptic.tick();
                  notifier.setMirrorFrontCamera(v);
                },
              ),
            ],
          ),

          const _SectionHeader('CAPTURE & FORMATS'),
          _SettingsGroup(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.crop,
                        color: LColors.yellow, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Aspect Ratio', style: LText.body),
                    ),
                    SegmentedButton<LuminaAspectRatio>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith((s) =>
                            s.contains(WidgetState.selected)
                                ? LColors.yellow
                                : const Color(0x22FFFFFF)),
                        foregroundColor: WidgetStateProperty.resolveWith((s) =>
                            s.contains(WidgetState.selected)
                                ? Colors.black
                                : Colors.white),
                      ),
                      segments: [
                        for (final r in LuminaAspectRatio.values)
                          ButtonSegment(
                            value: r,
                            label: Text(r.label, style: const TextStyle(fontSize: 12)),
                          ),
                      ],
                      selected: {settings.aspectRatio},
                      onSelectionChanged: (sel) {
                        Haptic.tick();
                        notifier.setAspectRatio(sel.first);
                      },
                    ),
                  ],
                ),
              ),
              _SwitchRow(
                icon: CupertinoIcons.bolt_horizontal_circle,
                title: 'Instant Save to Camera Roll',
                subtitle: 'Skip Studio and save directly when pressing shutter',
                value: settings.autoSaveToGallery,
                onChanged: (v) {
                  Haptic.tick();
                  notifier.setAutoSaveToGallery(v);
                },
              ),
              _SwitchRow(
                icon: CupertinoIcons.smallcircle_circle,
                title: 'Live / Motion Photo',
                subtitle: 'Enable motion indicator in camera chrome',
                value: settings.livePhoto,
                onChanged: (_) {
                  Haptic.tick();
                  notifier.toggleLivePhoto();
                },
              ),
              _SwitchRow(
                icon: CupertinoIcons.hand_draw,
                title: 'Shutter & Dial Haptics',
                subtitle: 'Tactile feedback ticks on zoom & capture',
                value: settings.hapticFeedback,
                onChanged: (v) {
                  Haptic.tick();
                  notifier.setHapticFeedback(v);
                },
              ),
            ],
          ),

          const _SectionHeader('ACCOUNT & LEGAL'),
          _SettingsGroup(
            children: [
              _NavRow(
                icon: CupertinoIcons.person_crop_circle,
                title: 'Account & Cloud Recipes',
                onTap: () => context.push('/account'),
              ),
              _NavRow(
                icon: CupertinoIcons.doc_text,
                title: 'Privacy Policy',
                onTap: () => showLegalSheet(context, LegalDocType.privacy),
              ),
              _NavRow(
                icon: CupertinoIcons.doc_checkmark,
                title: 'Terms of Service',
                onTap: () => showLegalSheet(context, LegalDocType.terms),
              ),
            ],
          ),

          const SizedBox(height: 20),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: LColors.red,
              side: const BorderSide(color: Color(0x55FF3B30)),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              Haptic.medium();
              notifier.resetDefaults();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Camera settings reset to defaults.')),
              );
            },
            child: const Text('Reset Camera Defaults'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
      child: Text(
        title,
        style: LText.caption.copyWith(
          color: LColors.textDim,
          letterSpacing: 0.8,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Glass(
      radius: 18,
      color: const Color(0x16FFFFFF),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              const Divider(height: 1, indent: 46, color: Colors.white12),
          ],
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: LColors.yellow, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: LText.body.copyWith(fontSize: 14.5)),
                Text(subtitle,
                    style: LText.caption
                        .copyWith(color: LColors.textDim, fontSize: 11)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: LColors.yellow,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Haptic.tick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: LColors.yellow, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: LText.body.copyWith(fontSize: 14.5))),
            const Icon(CupertinoIcons.chevron_right,
                color: Colors.white38, size: 18),
          ],
        ),
      ),
    );
  }
}
