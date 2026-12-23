import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'filter_models.dart';
import 'lut_generator.dart';

/// Razor-sharp, DPI-accurate photo preview with real-time Photographic Style +
/// LUT grading, texture glow/vignette overlays, and Before/After split compare.
class LutShaderView extends StatelessWidget {
  const LutShaderView({
    super.key,
    required this.image,
    required this.style,
    required this.lut,
    required this.intensity,
    required this.tone,
    required this.color,
    required this.textureOverlay,
    this.splitX = 0.0,
    this.fit = BoxFit.contain,
  });

  final ui.Image image;
  final PhotographicStyle style;
  final LutPreset lut;
  final double intensity; // 0..1
  final double tone; // -50..50
  final double color; // -50..50
  final TextureOverlay textureOverlay;
  final double splitX; // 0 = full graded, 0.5 = half split, 1.0 = full before
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final matrix = LutGenerator.buildPreviewColorMatrix(
      style: style.recipe,
      lut: lut.recipe,
      lutIntensity: lut.id == 'none' ? 0.0 : intensity,
      tone: tone,
      color: color,
    );

    final glow = textureOverlay == TextureOverlay.glow ? 0.35 : lut.defaultGlow;
    final vignette = lut.recipe.vignette;

    final original = RawImage(
      image: image,
      fit: fit,
      filterQuality: FilterQuality.high,
    );

    final graded = Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.matrix(matrix),
          child: RawImage(
            image: image,
            fit: fit,
            filterQuality: FilterQuality.high,
          ),
        ),
        if (glow > 0.02)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    Color.fromRGBO(255, 246, 224, (glow * 0.28).clamp(0.0, 0.25)),
                    Colors.transparent,
                  ],
                  radius: 0.85,
                ),
              ),
            ),
          ),
        if (vignette > 0.02)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    Colors.transparent,
                    Color.fromRGBO(0, 0, 0, (vignette * 0.55).clamp(0.0, 0.65)),
                  ],
                  stops: const [0.55, 1.0],
                  radius: 0.95,
                ),
              ),
            ),
          ),
      ],
    );

    if (splitX <= 0.005) return graded;
    if (splitX >= 0.995) return original;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cutX = constraints.maxWidth * splitX;
        return Stack(
          fit: StackFit.expand,
          children: [
            graded,
            ClipRect(
              clipper: _LeftClipper(cutX),
              child: original,
            ),
            Positioned(
              left: cutX - 1,
              top: 0,
              bottom: 0,
              child: Container(width: 2, color: const Color(0xFFFFD60A)),
            ),
          ],
        );
      },
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  _LeftClipper(this.width);
  final double width;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, size.height);

  @override
  bool shouldReclip(covariant _LeftClipper old) => old.width != width;
}
