import 'dart:math' as math;

/// A parametric colour grade. Every lattice node of a 33^3 LUT is produced by
/// running [apply] so every look works on first launch with no assets.
class FilterRecipe {
  const FilterRecipe({
    this.exposure = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.vibrance = 0,
    this.temp = 0,
    this.tint = 0,
    this.lift = 0,
    this.fade = 0,
    this.gamma = 1,
    this.shadowTint = const [0, 0, 0],
    this.highlightTint = const [0, 0, 0],
    this.warmHueBoost = 0,
    this.blueBoost = 0,
    this.greenBoost = 0,
    this.redMute = 0,
    this.mono = 0,
    this.vignette = 0,
  });

  final double exposure; // EV stops
  final double contrast; // -1..1
  final double saturation; // -1..1
  final double vibrance; // -1..1
  final double temp; // -1 cool .. +1 warm
  final double tint; // -1 green .. +1 magenta
  final double lift; // raised blacks 0..0.2
  final double fade; // lowered whites 0..0.2
  final double gamma;
  final List<double> shadowTint; // rgb offsets applied in shadows
  final List<double> highlightTint; // rgb offsets applied in highlights
  final double warmHueBoost; // extra saturation for reds/oranges/yellows
  final double blueBoost; // extra saturation for blues
  final double greenBoost; // extra saturation for greens
  final double redMute; // desaturate reds
  final double mono; // 0..1
  final double vignette; // 0..1 (applied in shader / export, not LUT)

  static double _clamp(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  /// Maps an input colour (0..1) to graded output colour.
  List<double> apply(double r, double g, double b) {
    if (exposure != 0) {
      final m = math.pow(2, exposure).toDouble();
      r *= m;
      g *= m;
      b *= m;
    }
    if (temp != 0) {
      r *= 1 + 0.16 * temp;
      b *= 1 - 0.20 * temp;
      g *= 1 + 0.02 * temp;
    }
    if (tint != 0) {
      g *= 1 - 0.12 * tint;
      r *= 1 + 0.03 * tint;
      b *= 1 + 0.03 * tint;
    }
    r = _clamp(r);
    g = _clamp(g);
    b = _clamp(b);

    if (contrast != 0) {
      double curve(double x) {
        final s = x * x * (3 - 2 * x); // smoothstep S-curve
        return x + (s - x) * contrast * 1.2;
      }

      r = curve(r);
      g = curve(g);
      b = curve(b);
    }

    var l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    final ws = (1 - l) * (1 - l);
    final wh = l * l;
    r += shadowTint[0] * ws + highlightTint[0] * wh;
    g += shadowTint[1] * ws + highlightTint[1] * wh;
    b += shadowTint[2] * ws + highlightTint[2] * wh;

    l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    final sat = mx <= 0 ? 0.0 : (mx - mn) / mx;
    var sMul = 1 + saturation + vibrance * (1 - sat);

    // Hue weighted boosts.
    if (warmHueBoost != 0 || blueBoost != 0 || greenBoost != 0 || redMute != 0) {
      final d = mx - mn;
      if (d > 1e-5) {
        double h;
        if (mx == r) {
          h = ((g - b) / d) % 6;
        } else if (mx == g) {
          h = (b - r) / d + 2;
        } else {
          h = (r - g) / d + 4;
        }
        h *= 60;
        if (h < 0) h += 360;
        double band(double c, double w) {
          var dh = (h - c).abs();
          if (dh > 180) dh = 360 - dh;
          return dh >= w ? 0 : 1 - dh / w;
        }

        sMul += warmHueBoost * band(30, 50);
        sMul += blueBoost * band(220, 60);
        sMul += greenBoost * band(120, 60);
        sMul -= redMute * band(0, 25);
      }
    }
    r = l + (r - l) * sMul;
    g = l + (g - l) * sMul;
    b = l + (b - l) * sMul;

    if (mono > 0) {
      final y = _clamp(0.2126 * r + 0.7152 * g + 0.0722 * b);
      r = r + (y - r) * mono;
      g = g + (y - g) * mono;
      b = b + (y - b) * mono;
    }

    if (gamma != 1) {
      final ig = 1 / gamma;
      r = math.pow(_clamp(r), ig).toDouble();
      g = math.pow(_clamp(g), ig).toDouble();
      b = math.pow(_clamp(b), ig).toDouble();
    }
    final k = 1 - lift - fade;
    return [
      _clamp(lift + _clamp(r) * k),
      _clamp(lift + _clamp(g) * k),
      _clamp(lift + _clamp(b) * k),
    ];
  }
}
