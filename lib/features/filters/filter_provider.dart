import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'filter_models.dart';

/// Persistent creative state for Photographic Styles, LUTs, Texture Overlays,
/// and Natural Beauty Engine.
class FilterState {
  const FilterState({
    this.styleId = 'standard',
    this.tone = 0.0, // -50..50
    this.color = 0.0, // -50..50
    this.textureOverlay = TextureOverlay.standard,
    this.lutId = 'none',
    this.lutIntensity = 0.85,
    this.beauty = const BeautySettings(),
  });

  final String styleId;
  final double tone;
  final double color;
  final TextureOverlay textureOverlay;
  final String lutId;
  final double lutIntensity;
  final BeautySettings beauty;

  PhotographicStyle get style => FilterCatalog.styleById(styleId);
  LutPreset get lut => FilterCatalog.lutById(lutId);

  FilterState copyWith({
    String? styleId,
    double? tone,
    double? color,
    TextureOverlay? textureOverlay,
    String? lutId,
    double? lutIntensity,
    BeautySettings? beauty,
  }) {
    return FilterState(
      styleId: styleId ?? this.styleId,
      tone: tone ?? this.tone,
      color: color ?? this.color,
      textureOverlay: textureOverlay ?? this.textureOverlay,
      lutId: lutId ?? this.lutId,
      lutIntensity: lutIntensity ?? this.lutIntensity,
      beauty: beauty ?? this.beauty,
    );
  }
}

class FilterNotifier extends Notifier<FilterState> {
  static const _kStyleId = 'lumina_style_id';
  static const _kTone = 'lumina_tone';
  static const _kColor = 'lumina_color';
  static const _kTexture = 'lumina_texture';
  static const _kLutId = 'lumina_lut_id';
  static const _kLutIntensity = 'lumina_lut_intensity';

  @override
  FilterState build() {
    _restore();
    return const FilterState();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final texName = prefs.getString(_kTexture);
    final tex = TextureOverlay.values.firstWhere(
      (t) => t.name == texName,
      orElse: () => TextureOverlay.standard,
    );
    state = state.copyWith(
      styleId: prefs.getString(_kStyleId) ?? 'standard',
      tone: prefs.getDouble(_kTone) ?? 0.0,
      color: prefs.getDouble(_kColor) ?? 0.0,
      textureOverlay: tex,
      lutId: prefs.getString(_kLutId) ?? 'none',
      lutIntensity: prefs.getDouble(_kLutIntensity) ?? 0.85,
    );
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kStyleId, state.styleId);
    await prefs.setDouble(_kTone, state.tone);
    await prefs.setDouble(_kColor, state.color);
    await prefs.setString(_kTexture, state.textureOverlay.name);
    await prefs.setString(_kLutId, state.lutId);
    await prefs.setDouble(_kLutIntensity, state.lutIntensity);
  }

  void selectStyle(PhotographicStyle style) {
    state = state.copyWith(
      styleId: style.id,
      tone: style.defaultTone,
      color: style.defaultColor,
    );
    _persist();
  }

  void setToneAndColor(double tone, double color) {
    state = state.copyWith(
      tone: tone.clamp(-50.0, 50.0),
      color: color.clamp(-50.0, 50.0),
    );
    _persist();
  }

  void setTextureOverlay(TextureOverlay overlay) {
    state = state.copyWith(textureOverlay: overlay);
    _persist();
  }

  void selectLut(LutPreset lut) {
    state = state.copyWith(lutId: lut.id);
    _persist();
  }

  void setLutIntensity(double value) {
    state = state.copyWith(lutIntensity: value.clamp(0.0, 1.0));
    _persist();
  }

  void updateBeauty(BeautySettings beauty) {
    state = state.copyWith(beauty: beauty);
  }

  void applyCloudRecipe({
    required String styleId,
    required double tone,
    required double color,
    required String lutId,
    required double lutIntensity,
    required BeautySettings beauty,
  }) {
    state = state.copyWith(
      styleId: styleId,
      tone: tone,
      color: color,
      lutId: lutId,
      lutIntensity: lutIntensity,
      beauty: beauty,
    );
    _persist();
  }
}

final filterProvider =
    NotifierProvider<FilterNotifier, FilterState>(FilterNotifier.new);
