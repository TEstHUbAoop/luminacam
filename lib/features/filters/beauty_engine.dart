import 'dart:math' as math;

import 'package:image/image.dart' as img;

import 'filter_models.dart';

/// Texture-preserving natural beauty engine using bilateral / frequency-separation
/// smoothing so blemishes soften while pores and skin micro-texture stay crisp.
class BeautyEngine {
  BeautyEngine._();

  /// Applies frequency-separation skin smoothing + optional Pro granular
  /// beauty adjustments (dark circle reduction, eye brighten, teeth whiten,
  /// subtle face contour, natural lip & blush tint) in place on [image].
  static img.Image applyBeauty(img.Image image, BeautySettings settings) {
    if (!settings.isActive) return image;

    final w = image.width;
    final h = image.height;
    final smoothStrength = settings.effectiveSmoothStrength;
    final preserve = settings.skinTexturePreservation.clamp(0.0, 1.0);

    // Clone source for frequency separation & bilateral neighborhood lookup.
    final src = img.Image.from(image);

    // Low-frequency pass (fast 1/4-scale separable blur — 16x faster on mobile).
    img.Image fastBlur(img.Image input, int radius) {
      final sw = math.max(32, input.width ~/ 4);
      final sh = math.max(32, input.height ~/ 4);
      final s = img.copyResize(input,
          width: sw, height: sh, interpolation: img.Interpolation.linear);
      final b = img.gaussianBlur(s, radius: math.max(1, radius));
      return img.copyResize(b,
          width: input.width,
          height: input.height,
          interpolation: img.Interpolation.linear);
    }

    final lowFreq = smoothStrength > 0.01 ? fastBlur(src, 2) : src;
    final fineFreq = smoothStrength > 0.01 ? fastBlur(src, 1) : src;

    final cx = w * 0.5;
    final cy = h * 0.45;
    final maxR = math.sqrt(cx * cx + cy * cy);

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = src.getPixel(x, y);
        var r = p.r.toDouble();
        var g = p.g.toDouble();
        var b = p.b.toDouble();

        // Skin-tone probability in YCbCr space (works across diverse skin tones).
        final cb = 128.0 - 0.168736 * r - 0.331264 * g + 0.5 * b;
        final cr = 128.0 + 0.5 * r - 0.418688 * g - 0.081312 * b;
        final isSkin = cb >= 75 && cb <= 130 && cr >= 132 && cr <= 176;

        if (isSkin && smoothStrength > 0.01) {
          final lp = lowFreq.getPixel(x, y);
          final fp = fineFreq.getPixel(x, y);

          // Bilateral edge gate: keep sharp edges (eyelashes, brows, hair).
          final diff = ((r - lp.r).abs() + (g - lp.g).abs() + (b - lp.b).abs()) /
              (3.0 * 255.0);
          final edgeWeight = math.exp(-(diff * diff) / 0.008);

          // Frequency separation: high-frequency micro-texture (pores).
          final hiR = r - fp.r;
          final hiG = g - fp.g;
          final hiB = b - fp.b;

          final blend = (smoothStrength * edgeWeight).clamp(0.0, 0.85);
          r = r * (1 - blend) + lp.r * blend + hiR * preserve * 0.85;
          g = g * (1 - blend) + lp.g * blend + hiG * preserve * 0.85;
          b = b * (1 - blend) + lp.b * blend + hiB * preserve * 0.85;

          // Subtle soft glow for Soft Glow preset.
          if (settings.preset == BeautyPreset.softGlow) {
            r += 5.0;
            g += 3.5;
            b += 2.5;
          }

          // Dark circle reduction: gently lift cooler shadowed skin tones.
          if (settings.darkCircleReduction > 0.01) {
            final luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
            if (luma > 0.18 && luma < 0.52) {
              final lift = settings.darkCircleReduction * 16.0 * (0.52 - luma);
              r += lift * 1.1;
              g += lift * 0.95;
              b += lift * 0.8;
            }
          }

          // Natural lip & blush tint: warm rosy lift in mid-warm skin/lip tones.
          if (settings.lipAndBlushTint > 0.01 && cr > 144) {
            final t = settings.lipAndBlushTint * 14.0;
            r += t;
            g -= t * 0.25;
            b += t * 0.15;
          }
        }

        // Eye brighten: boost local crispness & luminance in upper-mid portrait band.
        if (settings.eyeBrighten > 0.01 &&
            y > h * 0.22 &&
            y < h * 0.55 &&
            x > w * 0.2 &&
            x < w * 0.8) {
          final luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
          if (luma > 0.65) {
            final boost = settings.eyeBrighten * 14.0;
            r += boost;
            g += boost;
            b += boost * 1.05;
          }
        }

        // Teeth whiten: reduce yellow cast in bright lower-mid portrait region.
        if (settings.teethWhiten > 0.01 &&
            y > h * 0.45 &&
            y < h * 0.78 &&
            x > w * 0.28 &&
            x < w * 0.72) {
          final luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
          if (luma > 0.58 && r > b && g > b) {
            final wAmt = settings.teethWhiten;
            final avg = (r + g + b) / 3.0;
            r = r + (avg - r) * wAmt * 0.45 + wAmt * 6.0;
            g = g + (avg - g) * wAmt * 0.45 + wAmt * 6.0;
            b = b + (avg - b) * wAmt * 0.65 + wAmt * 9.0;
          }
        }

        // Subtle face contour: gentle sculptural highlight at center & soft edge falloff.
        if (settings.faceContour > 0.01) {
          final dist = math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) / maxR;
          final sculpt = (0.35 - dist) * settings.faceContour * 16.0;
          r += sculpt;
          g += sculpt;
          b += sculpt;
        }

        image.setPixelRgba(
          x,
          y,
          r.round().clamp(0, 255),
          g.round().clamp(0, 255),
          b.round().clamp(0, 255),
          p.a.toInt(),
        );
      }
    }

    return image;
  }
}
