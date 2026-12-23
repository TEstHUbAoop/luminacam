import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import 'filter_models.dart';
import 'filter_recipe.dart';

/// Programmatically generates valid 33x33x33 3D `.cube` Lookup Table data
/// and 1089x33 RGBA GPU LUT textures in memory/cache so every filter works
/// immediately on first launch with zero missing asset errors.
class LutGenerator {
  LutGenerator._();

  static const int lutSize = 33;
  static const int stripWidth = lutSize * lutSize; // 1089

  static final Map<String, Float32List> _lutCache = {};
  static final Map<String, ui.Image> _textureCache = {};

  /// Returns the 33x33x33 RGB float lattice (`33*33*33*3` floats, B-major, G, R).
  static Float32List getLutData(String id, FilterRecipe recipe) {
    return _lutCache.putIfAbsent(id, () => generateLutLattice(recipe));
  }

  /// Generates a 33x33x33 3D LUT lattice from a [FilterRecipe].
  static Float32List generateLutLattice(FilterRecipe recipe) {
    const n = lutSize;
    final out = Float32List(n * n * n * 3);
    var idx = 0;
    const inv = 1.0 / (n - 1);
    for (var b = 0; b < n; b++) {
      final bf = b * inv;
      for (var g = 0; g < n; g++) {
        final gf = g * inv;
        for (var r = 0; r < n; r++) {
          final rf = r * inv;
          final c = recipe.apply(rf, gf, bf);
          out[idx++] = c[0];
          out[idx++] = c[1];
          out[idx++] = c[2];
        }
      }
    }
    return out;
  }

  /// Generates a valid Adobe `.cube` 3D LUT text representation (33x33x33)
  /// and optionally caches it in the app's temporary/cache directory.
  static String buildCubeFileContent(String title, FilterRecipe recipe) {
    final data = generateLutLattice(recipe);
    final sb = StringBuffer()
      ..writeln('# Generated procedurally by LuminaCam')
      ..writeln('TITLE "$title"')
      ..writeln('LUT_3D_SIZE $lutSize')
      ..writeln('DOMAIN_MIN 0.0 0.0 0.0')
      ..writeln('DOMAIN_MAX 1.0 1.0 1.0');
    for (var i = 0; i < data.length; i += 3) {
      sb
        ..write(data[i].toStringAsFixed(6))
        ..write(' ')
        ..write(data[i + 1].toStringAsFixed(6))
        ..write(' ')
        ..writeln(data[i + 2].toStringAsFixed(6));
    }
    return sb.toString();
  }

  /// Writes a `.cube` file to cache if not already present and returns its path.
  static Future<File> ensureCachedCubeFile(LutPreset preset) async {
    final dir = await getTemporaryDirectory();
    final lutDir = Directory('${dir.path}${Platform.pathSeparator}luts');
    if (!await lutDir.exists()) {
      await lutDir.create(recursive: true);
    }
    final file = File('${lutDir.path}${Platform.pathSeparator}${preset.id}.cube');
    if (!await file.exists()) {
      await file.writeAsString(
        buildCubeFileContent(preset.name, preset.recipe),
      );
    }
    return file;
  }

  /// Builds a 1089x33 RGBA8 GPU texture (`ui.Image`) for `shaders/lut.frag`.
  static Future<ui.Image> getLutTexture(
    String cacheKey,
    FilterRecipe styleRecipe,
    FilterRecipe lutRecipe,
  ) async {
    final existing = _textureCache[cacheKey];
    if (existing != null) return existing;

    const n = lutSize;
    const w = stripWidth;
    final pixels = Uint8List(w * n * 4);
    const inv = 1.0 / (n - 1);

    for (var b = 0; b < n; b++) {
      final bf = b * inv;
      for (var g = 0; g < n; g++) {
        final gf = g * inv;
        for (var r = 0; r < n; r++) {
          final rf = r * inv;
          // Compose Photographic Style first, then Instagram/Cinema LUT.
          final s = styleRecipe.apply(rf, gf, bf);
          final c = lutRecipe.apply(s[0], s[1], s[2]);
          final x = b * n + r;
          final y = g;
          final offset = (y * w + x) * 4;
          pixels[offset] = (c[0] * 255.0).round().clamp(0, 255);
          pixels[offset + 1] = (c[1] * 255.0).round().clamp(0, 255);
          pixels[offset + 2] = (c[2] * 255.0).round().clamp(0, 255);
          pixels[offset + 3] = 255;
        }
      }
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      w,
      n,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final img = await completer.future;
    _textureCache[cacheKey] = img;
    return img;
  }

  /// Trilinear CPU lookup on a 33x33x33 float lattice (used in export Isolate).
  static void applyLutTrilinear(
    Float32List lut,
    double r,
    double g,
    double b,
    List<double> out,
  ) {
    const maxIdx = lutSize - 1;
    final rs = (r.clamp(0.0, 1.0)) * maxIdx;
    final gs = (g.clamp(0.0, 1.0)) * maxIdx;
    final bs = (b.clamp(0.0, 1.0)) * maxIdx;

    final r0 = rs.floor();
    final g0 = gs.floor();
    final b0 = bs.floor();
    final r1 = r0 < maxIdx ? r0 + 1 : maxIdx;
    final g1 = g0 < maxIdx ? g0 + 1 : maxIdx;
    final b1 = b0 < maxIdx ? b0 + 1 : maxIdx;

    final dr = rs - r0;
    final dg = gs - g0;
    final db = bs - b0;

    int idx(int bi, int gi, int ri) => ((bi * lutSize + gi) * lutSize + ri) * 3;

    final i000 = idx(b0, g0, r0);
    final i001 = idx(b0, g0, r1);
    final i010 = idx(b0, g1, r0);
    final i011 = idx(b0, g1, r1);
    final i100 = idx(b1, g0, r0);
    final i101 = idx(b1, g0, r1);
    final i110 = idx(b1, g1, r0);
    final i111 = idx(b1, g1, r1);

    for (var ch = 0; ch < 3; ch++) {
      final c00 = lut[i000 + ch] * (1 - dr) + lut[i001 + ch] * dr;
      final c01 = lut[i010 + ch] * (1 - dr) + lut[i011 + ch] * dr;
      final c10 = lut[i100 + ch] * (1 - dr) + lut[i101 + ch] * dr;
      final c11 = lut[i110 + ch] * (1 - dr) + lut[i111 + ch] * dr;
      final c0 = c00 * (1 - dg) + c01 * dg;
      final c1 = c10 * (1 - dg) + c11 * dg;
      out[ch] = c0 * (1 - db) + c1 * db;
    }
  }

  /// Derives a punchy, accurate 4x5 [ColorFilter] matrix from a style + LUT +
  /// 2D pad tone/color for 60fps live viewfinder and razor-sharp Studio preview.
  static List<double> buildPreviewColorMatrix({
    required FilterRecipe style,
    required FilterRecipe lut,
    required double lutIntensity,
    required double tone, // -50..50
    required double color, // -50..50
  }) {
    final t = tone / 50.0;
    final c = color / 50.0;

    final temp = (style.temp + lut.temp * lutIntensity + c * 0.35).clamp(-1.0, 1.0);
    final tint = (style.tint + lut.tint * lutIntensity).clamp(-1.0, 1.0);
    final contrast =
        (style.contrast + lut.contrast * lutIntensity - t * 0.16).clamp(-0.6, 0.85);
    final sat = (1.0 +
            style.saturation +
            (lut.saturation + lut.vibrance * 0.75 + lut.warmHueBoost * 0.35) *
                lutIntensity +
            c * 0.45)
        .clamp(0.0, 2.0);
    final mono = (lut.mono * lutIntensity).clamp(0.0, 1.0);
    final effectiveSat = sat * (1.0 - mono);
    final bright =
        (style.exposure + lut.exposure * lutIntensity + t * 0.28) * 38.0 +
            (style.lift + lut.lift * lutIntensity) * 115.0;

    final rTint = (style.highlightTint[0] + lut.highlightTint[0] * lutIntensity) * 160.0;
    final gTint = (style.highlightTint[1] + lut.highlightTint[1] * lutIntensity) * 160.0;
    final bTint = (style.highlightTint[2] + lut.highlightTint[2] * lutIntensity) * 160.0;

    final rGain = (1.0 + temp * 0.22 + tint * 0.08) * (1.0 + contrast * 0.65);
    final gGain = (1.0 - tint * 0.10) * (1.0 + contrast * 0.65);
    final bGain = (1.0 - temp * 0.24 + tint * 0.08) * (1.0 + contrast * 0.65);

    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;
    final invSat = 1.0 - effectiveSat;
    final cOff = -contrast * 46.0 + bright;

    return <double>[
      (lr * invSat + effectiveSat) * rGain,
      lg * invSat * rGain,
      lb * invSat * rGain,
      0,
      cOff + rTint,
      lr * invSat * gGain,
      (lg * invSat + effectiveSat) * gGain,
      lb * invSat * gGain,
      0,
      cOff + gTint,
      lr * invSat * bGain,
      lg * invSat * bGain,
      (lb * invSat + effectiveSat) * bGain,
      0,
      cOff + bTint,
      0,
      0,
      0,
      1,
      0,
    ];
  }
}
