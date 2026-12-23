import 'package:flutter/material.dart';

import 'filter_recipe.dart';

/// Texture overlay modes for Apple-inspired Photographic Styles.
enum TextureOverlay {
  standard('Standard'),
  softSkin('Soft Skin'),
  glow('Glow'),
  filmGrain('Film Grain');

  const TextureOverlay(this.label);
  final String label;
}

/// An Apple-aligned Photographic Style.
class PhotographicStyle {
  const PhotographicStyle({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.swatch,
    required this.defaultTone,
    required this.defaultColor,
    required this.recipe,
    this.isPro = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final Color swatch;
  final double defaultTone; // -50..50
  final double defaultColor; // -50..50
  final FilterRecipe recipe;
  final bool isPro;
}

/// An Instagram Classic / Story / Pro Cinema LUT preset.
class LutPreset {
  const LutPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.swatch,
    required this.recipe,
    this.isPro = false,
    this.defaultGrain = 0,
    this.defaultGlow = 0,
    this.defaultSoftSkin = 0,
  });

  final String id;
  final String name;
  final String category;
  final Color swatch;
  final FilterRecipe recipe;
  final bool isPro;
  final double defaultGrain;
  final double defaultGlow;
  final double defaultSoftSkin;
}

/// Free one-tap beauty presets.
enum BeautyPreset {
  off('Off'),
  natural('Natural'),
  clearSkin('Clear Skin'),
  softGlow('Soft Glow');

  const BeautyPreset(this.label);
  final String label;
}

/// Full beauty configuration (3 Free one-tap presets + 6 Pro granular sliders).
class BeautySettings {
  const BeautySettings({
    this.preset = BeautyPreset.off,
    this.skinTexturePreservation = 0.75,
    this.darkCircleReduction = 0.0,
    this.eyeBrighten = 0.0,
    this.teethWhiten = 0.0,
    this.faceContour = 0.0,
    this.lipAndBlushTint = 0.0,
  });

  final BeautyPreset preset;
  final double skinTexturePreservation; // 0..1 (higher = crisper pores)
  final double darkCircleReduction; // 0..1
  final double eyeBrighten; // 0..1
  final double teethWhiten; // 0..1
  final double faceContour; // 0..1
  final double lipAndBlushTint; // 0..1

  bool get isActive =>
      preset != BeautyPreset.off ||
      darkCircleReduction > 0.01 ||
      eyeBrighten > 0.01 ||
      teethWhiten > 0.01 ||
      faceContour > 0.01 ||
      lipAndBlushTint > 0.01;

  /// Effective smoothing strength derived from preset + texture preservation.
  double get effectiveSmoothStrength {
    final base = switch (preset) {
      BeautyPreset.off => 0.0,
      BeautyPreset.natural => 0.30,
      BeautyPreset.clearSkin => 0.55,
      BeautyPreset.softGlow => 0.45,
    };
    return (base * (1.25 - 0.5 * skinTexturePreservation)).clamp(0.0, 0.85);
  }

  BeautySettings copyWith({
    BeautyPreset? preset,
    double? skinTexturePreservation,
    double? darkCircleReduction,
    double? eyeBrighten,
    double? teethWhiten,
    double? faceContour,
    double? lipAndBlushTint,
  }) {
    return BeautySettings(
      preset: preset ?? this.preset,
      skinTexturePreservation:
          skinTexturePreservation ?? this.skinTexturePreservation,
      darkCircleReduction: darkCircleReduction ?? this.darkCircleReduction,
      eyeBrighten: eyeBrighten ?? this.eyeBrighten,
      teethWhiten: teethWhiten ?? this.teethWhiten,
      faceContour: faceContour ?? this.faceContour,
      lipAndBlushTint: lipAndBlushTint ?? this.lipAndBlushTint,
    );
  }

  Map<String, dynamic> toJson() => {
        'preset': preset.name,
        'skin_texture_preservation': skinTexturePreservation,
        'dark_circle_reduction': darkCircleReduction,
        'eye_brighten': eyeBrighten,
        'teeth_whiten': teethWhiten,
        'face_contour': faceContour,
        'lip_and_blush_tint': lipAndBlushTint,
      };

  factory BeautySettings.fromJson(Map<String, dynamic> json) {
    final presetName = json['preset'] as String? ?? 'off';
    final preset = BeautyPreset.values.firstWhere(
      (p) => p.name == presetName,
      orElse: () => BeautyPreset.off,
    );
    return BeautySettings(
      preset: preset,
      skinTexturePreservation:
          (json['skin_texture_preservation'] as num?)?.toDouble() ?? 0.75,
      darkCircleReduction:
          (json['dark_circle_reduction'] as num?)?.toDouble() ?? 0.0,
      eyeBrighten: (json['eye_brighten'] as num?)?.toDouble() ?? 0.0,
      teethWhiten: (json['teeth_whiten'] as num?)?.toDouble() ?? 0.0,
      faceContour: (json['face_contour'] as num?)?.toDouble() ?? 0.0,
      lipAndBlushTint: (json['lip_and_blush_tint'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Complete catalog of Apple-aligned Photographic Styles + Instagram/Cinema LUTs.
class FilterCatalog {
  FilterCatalog._();

  /// 7 Apple-Aligned Photographic Styles (Free).
  static const List<PhotographicStyle> photographicStyles = [
    PhotographicStyle(
      id: 'standard',
      name: 'Standard',
      subtitle: 'True-to-life Apple rendering',
      swatch: Color(0xFF9E9E9E),
      defaultTone: 0,
      defaultColor: 0,
      recipe: FilterRecipe(),
    ),
    PhotographicStyle(
      id: 'bright',
      name: 'Bright',
      subtitle: 'Luminous skin tones & lifted shadows',
      swatch: Color(0xFFFFF3CD),
      defaultTone: 18,
      defaultColor: 6,
      recipe: FilterRecipe(
        exposure: 0.16,
        lift: 0.04,
        gamma: 1.08,
        vibrance: 0.10,
        warmHueBoost: 0.08,
      ),
    ),
    PhotographicStyle(
      id: 'neutral',
      name: 'Neutral',
      subtitle: 'Balanced editorial contrast',
      swatch: Color(0xFFBDBDBD),
      defaultTone: 0,
      defaultColor: -4,
      recipe: FilterRecipe(
        contrast: 0.06,
        saturation: -0.05,
        vibrance: 0.05,
      ),
    ),
    PhotographicStyle(
      id: 'amber',
      name: 'Amber',
      subtitle: 'Rich golden warmth',
      swatch: Color(0xFFFFB347),
      defaultTone: -6,
      defaultColor: 26,
      recipe: FilterRecipe(
        temp: 0.34,
        contrast: 0.10,
        warmHueBoost: 0.22,
        shadowTint: [0.03, 0.01, -0.02],
        highlightTint: [0.04, 0.02, -0.03],
      ),
    ),
    PhotographicStyle(
      id: 'gold',
      name: 'Gold',
      subtitle: 'Sunlit honey highlights',
      swatch: Color(0xFFFFD60A),
      defaultTone: 6,
      defaultColor: 22,
      recipe: FilterRecipe(
        exposure: 0.08,
        temp: 0.28,
        vibrance: 0.12,
        highlightTint: [0.05, 0.04, -0.03],
        warmHueBoost: 0.16,
      ),
    ),
    PhotographicStyle(
      id: 'rose_gold',
      name: 'Rose Gold',
      subtitle: 'Warm peachy-pink skin glow',
      swatch: Color(0xFFF4A7B9),
      defaultTone: 8,
      defaultColor: 16,
      recipe: FilterRecipe(
        temp: 0.18,
        tint: 0.20,
        lift: 0.02,
        highlightTint: [0.04, 0.01, 0.02],
        warmHueBoost: 0.14,
      ),
    ),
    PhotographicStyle(
      id: 'cool_rose',
      name: 'Cool Rose',
      subtitle: 'Crisp cool-undertone editorial portrait',
      swatch: Color(0xFFD6A2C4),
      defaultTone: -4,
      defaultColor: -16,
      recipe: FilterRecipe(
        temp: -0.22,
        tint: 0.22,
        contrast: 0.12,
        shadowTint: [-0.01, -0.01, 0.03],
        highlightTint: [0.03, 0.0, 0.03],
      ),
    ),
  ];

  /// 10 Free Instagram Favorites + 12 Locked Pro Cinema & Vintage LUTs.
  static const List<LutPreset> lutPresets = [
    LutPreset(
      id: 'none',
      name: 'Original',
      category: 'Free',
      swatch: Color(0xFF424242),
      recipe: FilterRecipe(),
    ),
    // --- 10 Free Instagram Favorites ---
    LutPreset(
      id: 'clarendon',
      name: 'Clarendon',
      category: 'Instagram',
      swatch: Color(0xFF3FA9F5),
      recipe: FilterRecipe(
        contrast: 0.26,
        vibrance: 0.18,
        saturation: 0.08,
        shadowTint: [-0.02, 0.0, 0.03],
        highlightTint: [-0.01, 0.02, 0.05],
        blueBoost: 0.18,
      ),
    ),
    LutPreset(
      id: 'juno',
      name: 'Juno',
      category: 'Instagram',
      swatch: Color(0xFFFF7043),
      recipe: FilterRecipe(
        contrast: 0.22,
        temp: 0.18,
        warmHueBoost: 0.30,
        shadowTint: [-0.02, 0.01, 0.02],
        vibrance: 0.14,
      ),
    ),
    LutPreset(
      id: 'valencia',
      name: 'Valencia',
      category: 'Instagram',
      swatch: Color(0xFFFFCA6B),
      recipe: FilterRecipe(
        exposure: 0.10,
        temp: 0.30,
        lift: 0.03,
        fade: 0.04,
        highlightTint: [0.04, 0.03, -0.02],
        shadowTint: [0.02, 0.01, -0.01],
      ),
    ),
    LutPreset(
      id: 'lark',
      name: 'Lark',
      category: 'Instagram',
      swatch: Color(0xFF7FD1AE),
      recipe: FilterRecipe(
        exposure: 0.14,
        contrast: -0.06,
        redMute: 0.24,
        blueBoost: 0.22,
        greenBoost: 0.20,
        highlightTint: [0.01, 0.02, 0.02],
      ),
    ),
    LutPreset(
      id: 'gingham',
      name: 'Gingham',
      category: 'Instagram',
      swatch: Color(0xFFE5D4C0),
      recipe: FilterRecipe(
        contrast: -0.14,
        saturation: -0.18,
        lift: 0.07,
        fade: 0.05,
        temp: 0.12,
        highlightTint: [0.03, 0.02, 0.01],
      ),
    ),
    LutPreset(
      id: 'mayfair',
      name: 'Mayfair',
      category: 'Instagram',
      swatch: Color(0xFFF6B2C1),
      recipe: FilterRecipe(
        exposure: 0.06,
        temp: 0.14,
        tint: 0.16,
        contrast: 0.08,
        vignette: 0.35,
        highlightTint: [0.03, 0.01, 0.02],
      ),
    ),
    LutPreset(
      id: 'aden',
      name: 'Aden',
      category: 'Instagram',
      swatch: Color(0xFFD8B8D8),
      recipe: FilterRecipe(
        contrast: -0.18,
        saturation: -0.14,
        tint: 0.16,
        lift: 0.05,
        shadowTint: [0.02, 0.0, 0.03],
      ),
    ),
    LutPreset(
      id: 'paris',
      name: 'Paris',
      category: 'Story',
      swatch: Color(0xFFFFD8E4),
      defaultSoftSkin: 0.45,
      defaultGlow: 0.25,
      recipe: FilterRecipe(
        exposure: 0.10,
        contrast: -0.10,
        lift: 0.04,
        temp: 0.10,
        tint: 0.12,
        saturation: -0.06,
      ),
    ),
    LutPreset(
      id: 'oslo',
      name: 'Oslo',
      category: 'Story',
      swatch: Color(0xFFB5D8EB),
      recipe: FilterRecipe(
        exposure: 0.08,
        contrast: 0.18,
        temp: -0.14,
        blueBoost: 0.12,
        vibrance: 0.06,
      ),
    ),
    LutPreset(
      id: 'tokyo',
      name: 'Tokyo',
      category: 'Story',
      swatch: Color(0xFF757575),
      recipe: FilterRecipe(
        mono: 1.0,
        contrast: 0.34,
        exposure: 0.04,
      ),
    ),

    // --- 12 Locked Pro Cinema & Vintage LUTs ---
    LutPreset(
      id: 'xpro2',
      name: 'X-Pro II',
      category: 'Pro Vintage',
      swatch: Color(0xFF2B6E8C),
      isPro: true,
      recipe: FilterRecipe(
        contrast: 0.36,
        saturation: 0.18,
        temp: 0.12,
        shadowTint: [-0.03, 0.02, 0.06],
        highlightTint: [0.05, 0.04, -0.04],
        vignette: 0.55,
      ),
    ),
    LutPreset(
      id: 'ludwig',
      name: 'Ludwig',
      category: 'Pro Vintage',
      swatch: Color(0xFFC84B31),
      isPro: true,
      recipe: FilterRecipe(
        contrast: 0.30,
        saturation: -0.16,
        warmHueBoost: 0.42,
        shadowTint: [-0.02, -0.02, -0.01],
      ),
    ),
    LutPreset(
      id: 'nashville',
      name: 'Nashville',
      category: 'Pro Vintage',
      swatch: Color(0xFFE09F9F),
      isPro: true,
      recipe: FilterRecipe(
        temp: 0.24,
        tint: 0.24,
        contrast: -0.08,
        lift: 0.06,
        fade: 0.04,
        shadowTint: [0.02, 0.0, 0.05],
        highlightTint: [0.05, 0.03, -0.02],
      ),
    ),
    LutPreset(
      id: 'lofi',
      name: 'Lo-Fi',
      category: 'Pro Vintage',
      swatch: Color(0xFF6B3FA0),
      isPro: true,
      recipe: FilterRecipe(
        contrast: 0.38,
        saturation: 0.28,
        vignette: 0.40,
        shadowTint: [-0.02, -0.01, 0.02],
      ),
    ),
    LutPreset(
      id: 'portra_400',
      name: 'Kodak Portra 400',
      category: 'Pro Film',
      swatch: Color(0xFFE8B87D),
      isPro: true,
      defaultGrain: 0.22,
      recipe: FilterRecipe(
        exposure: 0.08,
        temp: 0.22,
        tint: 0.06,
        contrast: 0.08,
        lift: 0.03,
        fade: 0.03,
        warmHueBoost: 0.16,
        shadowTint: [0.01, 0.02, 0.01],
      ),
    ),
    LutPreset(
      id: 'fuji_400h',
      name: 'Fuji Pro 400H',
      category: 'Pro Film',
      swatch: Color(0xFF8CC5B4),
      isPro: true,
      defaultGrain: 0.20,
      recipe: FilterRecipe(
        exposure: 0.10,
        temp: -0.10,
        tint: -0.14,
        contrast: -0.04,
        lift: 0.04,
        greenBoost: 0.18,
        blueBoost: 0.14,
      ),
    ),
    LutPreset(
      id: 'cinestill_800t',
      name: 'CineStill 800T',
      category: 'Pro Cinema',
      swatch: Color(0xFF1E88A8),
      isPro: true,
      defaultGrain: 0.28,
      defaultGlow: 0.30,
      recipe: FilterRecipe(
        temp: -0.34,
        contrast: 0.26,
        shadowTint: [-0.04, 0.03, 0.07],
        highlightTint: [0.06, 0.01, -0.02],
        warmHueBoost: 0.24,
      ),
    ),
    LutPreset(
      id: 'y2k_camcorder',
      name: 'Y2K Camcorder',
      category: 'Pro Retro',
      swatch: Color(0xFF8E9AAF),
      isPro: true,
      defaultGrain: 0.38,
      recipe: FilterRecipe(
        contrast: 0.18,
        saturation: -0.12,
        temp: -0.12,
        tint: -0.12,
        lift: 0.05,
        vignette: 0.45,
      ),
    ),
    LutPreset(
      id: 'ccd_2005',
      name: 'CCD Digital 2005',
      category: 'Pro Retro',
      swatch: Color(0xFF6C9BCF),
      isPro: true,
      defaultGrain: 0.25,
      recipe: FilterRecipe(
        exposure: 0.06,
        contrast: 0.24,
        vibrance: 0.20,
        temp: -0.08,
        blueBoost: 0.22,
        highlightTint: [0.02, 0.03, 0.05],
      ),
    ),
    LutPreset(
      id: 'seoul_glass',
      name: 'Seoul Glass Skin',
      category: 'Pro Portrait',
      swatch: Color(0xFFFFDCE5),
      isPro: true,
      defaultSoftSkin: 0.50,
      defaultGlow: 0.35,
      recipe: FilterRecipe(
        exposure: 0.16,
        contrast: -0.08,
        lift: 0.05,
        temp: -0.04,
        tint: 0.14,
        saturation: -0.08,
      ),
    ),
    LutPreset(
      id: 'buenos_aires',
      name: 'Buenos Aires Sunset',
      category: 'Pro Cinema',
      swatch: Color(0xFFFF6B4A),
      isPro: true,
      defaultGlow: 0.22,
      recipe: FilterRecipe(
        temp: 0.42,
        tint: 0.14,
        contrast: 0.18,
        warmHueBoost: 0.32,
        shadowTint: [0.03, -0.01, 0.03],
        highlightTint: [0.07, 0.03, -0.04],
      ),
    ),
    LutPreset(
      id: 'noir_35mm',
      name: 'Noir 35mm',
      category: 'Pro Film',
      swatch: Color(0xFF212121),
      isPro: true,
      defaultGrain: 0.40,
      recipe: FilterRecipe(
        mono: 1.0,
        contrast: 0.44,
        lift: 0.03,
        vignette: 0.50,
      ),
    ),
  ];

  static PhotographicStyle styleById(String id) =>
      photographicStyles.firstWhere(
        (s) => s.id == id,
        orElse: () => photographicStyles.first,
      );

  static LutPreset lutById(String id) => lutPresets.firstWhere(
        (l) => l.id == id,
        orElse: () => lutPresets.first,
      );
}
