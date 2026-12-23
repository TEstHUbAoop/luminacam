import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../monetization/billing_service.dart';
import '../monetization/paywall_sheet.dart';
import 'filter_models.dart';
import 'filter_provider.dart';

/// Interactive iPhone-style 2D Tone & Color Control Pad:
/// - Y-axis: Tone (`-50` to `+50`)
/// - X-axis: Color / Warmth (`-50` to `+50`)
class ToneColorPad extends StatelessWidget {
  const ToneColorPad({
    super.key,
    required this.tone,
    required this.color,
    required this.onChanged,
    this.size = 160,
  });

  final double tone; // -50..50
  final double color; // -50..50
  final void Function(double tone, double color) onChanged;
  final double size;

  void _handleLocal(Offset local) {
    final nx = (local.dx / size).clamp(0.0, 1.0);
    final ny = (local.dy / size).clamp(0.0, 1.0);
    final newColor = (nx * 100.0) - 50.0;
    final newTone = 50.0 - (ny * 100.0);
    onChanged(newTone, newColor);
  }

  @override
  Widget build(BuildContext context) {
    final dotX = ((color + 50.0) / 100.0).clamp(0.0, 1.0) * size;
    final dotY = ((50.0 - tone) / 100.0).clamp(0.0, 1.0) * size;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onPanStart: (d) {
            Haptic.tick();
            _handleLocal(d.localPosition);
          },
          onPanUpdate: (d) => _handleLocal(d.localPosition),
          onTapDown: (d) {
            Haptic.tick();
            _handleLocal(d.localPosition);
          },
          onDoubleTap: () {
            Haptic.light();
            onChanged(0, 0);
          },
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0x553FA9F5),
                  Color(0x44FFFFFF),
                  Color(0x55FFD60A),
                ],
              ),
              border: Border.all(color: Colors.white24, width: 1),
            ),
            child: Stack(
              children: [
                // Grid crosshairs
                CustomPaint(
                  size: Size.square(size),
                  painter: _PadGridPainter(),
                ),
                Positioned(
                  top: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Text('TONE +',
                        style: LText.caption
                            .copyWith(fontSize: 9, color: Colors.white60)),
                  ),
                ),
                Positioned(
                  bottom: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Text('TONE -',
                        style: LText.caption
                            .copyWith(fontSize: 9, color: Colors.white60)),
                  ),
                ),
                Positioned(
                  left: 6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Text('COOL',
                          style: LText.caption
                              .copyWith(fontSize: 9, color: Colors.white60)),
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: 1,
                      child: Text('WARM',
                          style: LText.caption
                              .copyWith(fontSize: 9, color: Colors.white60)),
                    ),
                  ),
                ),
                // Draggable puck
                Positioned(
                  left: dotX - 11,
                  top: dotY - 11,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: LColors.yellow,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 2),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 6),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'TONE ${tone >= 0 ? '+' : ''}${tone.round()}   COLOR ${color >= 0 ? '+' : ''}${color.round()}',
          style: LText.mono.copyWith(fontSize: 11, color: LColors.yellow),
        ),
      ],
    );
  }
}

class _PadGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white12
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 3; i++) {
      final pos = size.width * (i / 4);
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), p);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), p);
    }
    final center = Paint()
      ..color = Colors.white30
      ..strokeWidth = 1;
    canvas.drawLine(
        Offset(size.width / 2, 0), Offset(size.width / 2, size.height), center);
    canvas.drawLine(
        Offset(0, size.height / 2), Offset(size.width, size.height / 2), center);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Complete Apple Photographic Styles selector (7 styles + 2D Pad + Texture Overlays).
class PhotographicStylesPanel extends ConsumerWidget {
  const PhotographicStylesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final notifier = ref.read(filterProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 7 Apple-Aligned Photographic Styles strip
        SizedBox(
          height: 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: FilterCatalog.photographicStyles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final s = FilterCatalog.photographicStyles[i];
              final selected = s.id == filter.styleId;
              return GestureDetector(
                onTap: () {
                  Haptic.tick();
                  notifier.selectStyle(s);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0x33FFD60A)
                        : const Color(0x18FFFFFF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? LColors.yellow : Colors.white12,
                      width: selected ? 1.5 : 0.7,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: s.swatch,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white54, width: 1),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        s.name,
                        style: LText.caption.copyWith(
                          fontSize: 11,
                          color: selected ? LColors.yellow : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ToneColorPad(
              tone: filter.tone,
              color: filter.color,
              size: 148,
              onChanged: notifier.setToneAndColor,
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TEXTURE',
                    style: LText.caption
                        .copyWith(color: LColors.textDim, fontSize: 10)),
                const SizedBox(height: 6),
                for (final tex in TextureOverlay.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: GestureDetector(
                      onTap: () {
                        Haptic.tick();
                        notifier.setTextureOverlay(tex);
                      },
                      child: Container(
                        width: 112,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: filter.textureOverlay == tex
                              ? const Color(0x33FFD60A)
                              : const Color(0x16FFFFFF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: filter.textureOverlay == tex
                                ? LColors.yellow
                                : Colors.white12,
                          ),
                        ),
                        child: Text(
                          tex.label,
                          style: LText.caption.copyWith(
                            fontSize: 11,
                            color: filter.textureOverlay == tex
                                ? LColors.yellow
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Instagram Classic + Story + Pro Cinema LUT horizontal carousel + Intensity slider.
class LutCarouselPanel extends ConsumerWidget {
  const LutCarouselPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final isPro = ref.watch(isProProvider);
    final notifier = ref.read(filterProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: FilterCatalog.lutPresets.length,
            separatorBuilder: (_, _) => const SizedBox(width: 9),
            itemBuilder: (context, i) {
              final lut = FilterCatalog.lutPresets[i];
              final selected = lut.id == filter.lutId;
              final locked = lut.isPro && !isPro;
              return GestureDetector(
                onTap: () {
                  Haptic.tick();
                  if (locked) {
                    showPaywallSheet(context,
                        reason: 'Unlock "${lut.name}" & 11 more Pro Cinema LUTs');
                    return;
                  }
                  notifier.selectLut(lut);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 66,
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            lut.swatch.withValues(alpha: 0.92),
                            const Color(0xFF141418),
                            lut.swatch.withValues(alpha: 0.45),
                          ],
                        ),
                        border: Border.all(
                          color: selected ? LColors.yellow : Colors.white12,
                          width: selected ? 1.8 : 0.7,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: LColors.yellow.withValues(alpha: 0.25),
                                  blurRadius: 10,
                                ),
                              ]
                            : null,
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 5,
                            left: 6,
                            child: Text(
                              lut.isPro ? 'PRO' : lut.category.toUpperCase(),
                              style: LText.mono.copyWith(
                                fontSize: 7.5,
                                color: lut.isPro
                                    ? LColors.yellow
                                    : Colors.white70,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          if (locked)
                            const Positioned(
                              top: 4,
                              right: 5,
                              child: Icon(
                                CupertinoIcons.lock_fill,
                                size: 10,
                                color: LColors.yellow,
                              ),
                            ),
                          Positioned(
                            left: 6,
                            right: 6,
                            bottom: 6,
                            child: Text(
                              lut.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: LText.caption.copyWith(
                                fontSize: 10,
                                height: 1.1,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: selected ? 14 : 4,
                      height: 3,
                      decoration: BoxDecoration(
                        color: selected ? LColors.yellow : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (filter.lutId != 'none')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('INTENSITY',
                    style: LText.caption
                        .copyWith(fontSize: 10, color: LColors.textDim)),
                Expanded(
                  child: Slider(
                    value: filter.lutIntensity,
                    onChanged: notifier.setLutIntensity,
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '${(filter.lutIntensity * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: LText.mono.copyWith(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Natural Beauty Engine controls (3 Free one-tap presets + 6 Pro granular sliders).
class BeautyControlPanel extends ConsumerWidget {
  const BeautyControlPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final beauty = ref.watch(filterProvider).beauty;
    final isPro = ref.watch(isProProvider);
    final notifier = ref.read(filterProvider.notifier);

    void updateProSlider(BeautySettings next) {
      if (!isPro) {
        showPaywallSheet(context,
            reason: 'Unlock 6 Granular Natural Beauty Sliders with Pro');
        return;
      }
      notifier.updateBeauty(next);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 3 Free One-Tap Presets (+ Off)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final preset in BeautyPreset.values)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(preset.label),
                  selected: beauty.preset == preset,
                  selectedColor: LColors.yellow,
                  labelStyle: LText.caption.copyWith(
                    color: beauty.preset == preset ? Colors.black : Colors.white,
                  ),
                  backgroundColor: const Color(0x22FFFFFF),
                  onSelected: (_) {
                    Haptic.tick();
                    notifier.updateBeauty(beauty.copyWith(preset: preset));
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        // 6 Pro Granular Sliders
        SizedBox(
          height: 150,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _BeautySliderRow(
                label: 'Skin Texture Preservation',
                value: beauty.skinTexturePreservation,
                locked: !isPro,
                onChanged: (v) => updateProSlider(
                    beauty.copyWith(skinTexturePreservation: v)),
              ),
              _BeautySliderRow(
                label: 'Dark Circle Reduction',
                value: beauty.darkCircleReduction,
                locked: !isPro,
                onChanged: (v) =>
                    updateProSlider(beauty.copyWith(darkCircleReduction: v)),
              ),
              _BeautySliderRow(
                label: 'Eye Brighten',
                value: beauty.eyeBrighten,
                locked: !isPro,
                onChanged: (v) =>
                    updateProSlider(beauty.copyWith(eyeBrighten: v)),
              ),
              _BeautySliderRow(
                label: 'Teeth Whiten',
                value: beauty.teethWhiten,
                locked: !isPro,
                onChanged: (v) =>
                    updateProSlider(beauty.copyWith(teethWhiten: v)),
              ),
              _BeautySliderRow(
                label: 'Subtle Face Contour',
                value: beauty.faceContour,
                locked: !isPro,
                onChanged: (v) =>
                    updateProSlider(beauty.copyWith(faceContour: v)),
              ),
              _BeautySliderRow(
                label: 'Natural Lip & Blush Tint',
                value: beauty.lipAndBlushTint,
                locked: !isPro,
                onChanged: (v) =>
                    updateProSlider(beauty.copyWith(lipAndBlushTint: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BeautySliderRow extends StatelessWidget {
  const _BeautySliderRow({
    required this.label,
    required this.value,
    required this.locked,
    required this.onChanged,
  });

  final String label;
  final double value;
  final bool locked;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (locked)
          const Padding(
            padding: EdgeInsets.only(right: 5),
            child: Icon(CupertinoIcons.lock_fill,
                size: 12, color: LColors.yellow),
          ),
        SizedBox(
          width: 145,
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LText.caption.copyWith(fontSize: 11)),
        ),
        Expanded(
          child: Slider(
            value: value,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 30,
          child: Text(
            '${(value * 100).round()}',
            textAlign: TextAlign.right,
            style: LText.mono.copyWith(fontSize: 11),
          ),
        ),
      ],
    );
  }
}
