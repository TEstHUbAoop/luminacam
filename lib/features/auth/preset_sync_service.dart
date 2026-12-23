import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../filters/filter_models.dart';
import '../filters/filter_provider.dart';

class CloudPreset {
  const CloudPreset({
    required this.id,
    required this.name,
    required this.styleId,
    required this.toneValue,
    required this.colorValue,
    required this.lutId,
    required this.lutIntensity,
    required this.beautySettings,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String styleId;
  final double toneValue;
  final double colorValue;
  final String lutId;
  final double lutIntensity;
  final BeautySettings beautySettings;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'style_id': styleId,
        'tone_value': toneValue,
        'color_value': colorValue,
        'lut_id': lutId,
        'lut_intensity': lutIntensity,
        'beauty_settings': beautySettings.toJson(),
        'created_at': createdAt.toIso8601String(),
      };

  factory CloudPreset.fromJson(Map<String, dynamic> json) {
    return CloudPreset(
      id: json['id'] as String,
      name: json['name'] as String,
      styleId: json['style_id'] as String? ?? 'standard',
      toneValue: (json['tone_value'] as num?)?.toDouble() ?? 0.0,
      colorValue: (json['color_value'] as num?)?.toDouble() ?? 0.0,
      lutId: json['lut_id'] as String? ?? 'none',
      lutIntensity: (json['lut_intensity'] as num?)?.toDouble() ?? 0.85,
      beautySettings: BeautySettings.fromJson(
        (json['beauty_settings'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Syncs Pro user custom Photographic Style + LUT + Beauty recipes with
/// Supabase `public.user_presets` (RLS) and falls back seamlessly to local
/// encrypted/device storage when `.env` Supabase keys are not yet configured.
class PresetSyncService {
  static const _kLocalPresetsKey = 'lumina_local_presets_v1';

  SupabaseClient? get _client =>
      Env.hasSupabase ? Supabase.instance.client : null;

  Future<List<CloudPreset>> fetchPresets() async {
    final client = _client;
    if (client != null && client.auth.currentUser != null) {
      final rows = await client
          .from('user_presets')
          .select()
          .order('created_at', ascending: false);
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(CloudPreset.fromJson)
          .toList();
    }

    // Local device fallback
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLocalPresetsKey);
    if (raw == null || raw.isEmpty) return const [];
    final decoded = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return decoded.map(CloudPreset.fromJson).toList();
  }

  Future<CloudPreset> saveCurrentRecipe(String name, FilterState f) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client != null && user != null) {
      final inserted = await client
          .from('user_presets')
          .insert({
            'user_id': user.id,
            'name': name.trim(),
            'style_id': f.styleId,
            'tone_value': f.tone,
            'color_value': f.color,
            'lut_id': f.lutId,
            'lut_intensity': f.lutIntensity,
            'beauty_settings': f.beauty.toJson(),
          })
          .select()
          .single();
      return CloudPreset.fromJson(inserted);
    }

    // Save locally so recipes work immediately without Supabase keys
    final existing = await fetchPresets();
    final preset = CloudPreset(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      styleId: f.styleId,
      toneValue: f.tone,
      colorValue: f.color,
      lutId: f.lutId,
      lutIntensity: f.lutIntensity,
      beautySettings: f.beauty,
      createdAt: DateTime.now(),
    );
    final updated = [preset, ...existing];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kLocalPresetsKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
    return preset;
  }

  Future<void> deletePreset(String id) async {
    final client = _client;
    if (client != null && client.auth.currentUser != null) {
      await client.from('user_presets').delete().eq('id', id);
      return;
    }

    final existing = await fetchPresets();
    final updated = existing.where((p) => p.id != id).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kLocalPresetsKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }
}

final presetSyncServiceProvider =
    Provider<PresetSyncService>((ref) => PresetSyncService());

final cloudPresetsProvider = FutureProvider<List<CloudPreset>>((ref) async {
  return ref.read(presetSyncServiceProvider).fetchPresets();
});
