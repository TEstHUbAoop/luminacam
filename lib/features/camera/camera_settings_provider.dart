import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LuminaCameraMode {
  video('VIDEO'),
  photo('PHOTO'),
  portrait('PORTRAIT'),
  beauty('BEAUTY');

  const LuminaCameraMode(this.label);
  final String label;
}

enum LuminaFlashMode {
  off('Off'),
  auto('Auto'),
  on('On');

  const LuminaFlashMode(this.label);
  final String label;

  FlashMode toAwesome() => switch (this) {
        LuminaFlashMode.off => FlashMode.none,
        LuminaFlashMode.auto => FlashMode.auto,
        LuminaFlashMode.on => FlashMode.on,
      };
}

enum LuminaAspectRatio {
  ratio4x3('4:3', CameraAspectRatios.ratio_4_3),
  ratio16x9('16:9', CameraAspectRatios.ratio_16_9),
  ratio1x1('1:1', CameraAspectRatios.ratio_1_1);

  const LuminaAspectRatio(this.label, this.awesome);
  final String label;
  final CameraAspectRatios awesome;
}

enum LuminaTimer {
  off(0, 'Off'),
  s3(3, '3s'),
  s10(10, '10s');

  const LuminaTimer(this.seconds, this.label);
  final int seconds;
  final String label;
}

class CameraSettingsState {
  const CameraSettingsState({
    this.mode = LuminaCameraMode.photo,
    this.flash = LuminaFlashMode.auto,
    this.aspectRatio = LuminaAspectRatio.ratio4x3,
    this.timer = LuminaTimer.off,
    this.livePhoto = false,
    this.showGrid = true,
    this.showLevel = true,
    this.mirrorFrontCamera = true,
    this.autoSaveToGallery = true,
    this.proRawMode = false,
    this.hapticFeedback = true,
    this.exposureEv = 0.0, // -2.0 .. +2.0 EV
    this.zoomDisplay = 1.0, // 0.5x .. 4.0x
    this.isFrontCamera = false,
    this.lastPhotoPath,
  });

  final LuminaCameraMode mode;
  final LuminaFlashMode flash;
  final LuminaAspectRatio aspectRatio;
  final LuminaTimer timer;
  final bool livePhoto;
  final bool showGrid;
  final bool showLevel;
  final bool mirrorFrontCamera;
  final bool autoSaveToGallery;
  final bool proRawMode;
  final bool hapticFeedback;
  final double exposureEv;
  final double zoomDisplay;
  final bool isFrontCamera;
  final String? lastPhotoPath;

  /// Converts EV (`-2.0..+2.0`) into `camerawesome` brightness (`0.0..1.0`).
  double get normalizedBrightness => ((exposureEv + 2.0) / 4.0).clamp(0.0, 1.0);

  /// Converts display zoom (`0.5x..4.0x`) into `camerawesome` normalized zoom (`0.0..1.0`).
  double get normalizedZoom => ((zoomDisplay - 0.5) / 3.5).clamp(0.0, 1.0);

  CameraSettingsState copyWith({
    LuminaCameraMode? mode,
    LuminaFlashMode? flash,
    LuminaAspectRatio? aspectRatio,
    LuminaTimer? timer,
    bool? livePhoto,
    bool? showGrid,
    bool? showLevel,
    bool? mirrorFrontCamera,
    bool? autoSaveToGallery,
    bool? proRawMode,
    bool? hapticFeedback,
    double? exposureEv,
    double? zoomDisplay,
    bool? isFrontCamera,
    String? lastPhotoPath,
  }) {
    return CameraSettingsState(
      mode: mode ?? this.mode,
      flash: flash ?? this.flash,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      timer: timer ?? this.timer,
      livePhoto: livePhoto ?? this.livePhoto,
      showGrid: showGrid ?? this.showGrid,
      showLevel: showLevel ?? this.showLevel,
      mirrorFrontCamera: mirrorFrontCamera ?? this.mirrorFrontCamera,
      autoSaveToGallery: autoSaveToGallery ?? this.autoSaveToGallery,
      proRawMode: proRawMode ?? this.proRawMode,
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
      exposureEv: exposureEv ?? this.exposureEv,
      zoomDisplay: zoomDisplay ?? this.zoomDisplay,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      lastPhotoPath: lastPhotoPath ?? this.lastPhotoPath,
    );
  }
}

/// Persists camera preferences (aspect ratio, exposure EV, live photo, grid,
/// level, front-camera mirror, auto-save, haptics) across app restarts.
class CameraSettingsNotifier extends Notifier<CameraSettingsState> {
  static const _kAspect = 'lumina_aspect_ratio';
  static const _kExposure = 'lumina_exposure_ev';
  static const _kLivePhoto = 'lumina_live_photo';
  static const _kGrid = 'lumina_show_grid';
  static const _kLevel = 'lumina_show_level';
  static const _kMirrorFront = 'lumina_mirror_front';
  static const _kAutoSave = 'lumina_auto_save';
  static const _kProRaw = 'lumina_pro_raw';
  static const _kHaptics = 'lumina_haptics';

  @override
  CameraSettingsState build() {
    _restore();
    return const CameraSettingsState();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final aspectName = prefs.getString(_kAspect);
    final aspect = LuminaAspectRatio.values.firstWhere(
      (a) => a.name == aspectName,
      orElse: () => LuminaAspectRatio.ratio4x3,
    );
    state = state.copyWith(
      aspectRatio: aspect,
      exposureEv: (prefs.getDouble(_kExposure) ?? 0.0).clamp(-2.0, 2.0),
      livePhoto: prefs.getBool(_kLivePhoto) ?? false,
      showGrid: prefs.getBool(_kGrid) ?? true,
      showLevel: prefs.getBool(_kLevel) ?? true,
      mirrorFrontCamera: prefs.getBool(_kMirrorFront) ?? true,
      autoSaveToGallery: prefs.getBool(_kAutoSave) ?? true,
      proRawMode: prefs.getBool(_kProRaw) ?? false,
      hapticFeedback: prefs.getBool(_kHaptics) ?? true,
    );
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAspect, state.aspectRatio.name);
    await prefs.setDouble(_kExposure, state.exposureEv);
    await prefs.setBool(_kLivePhoto, state.livePhoto);
    await prefs.setBool(_kGrid, state.showGrid);
    await prefs.setBool(_kLevel, state.showLevel);
    await prefs.setBool(_kMirrorFront, state.mirrorFrontCamera);
    await prefs.setBool(_kAutoSave, state.autoSaveToGallery);
    await prefs.setBool(_kProRaw, state.proRawMode);
    await prefs.setBool(_kHaptics, state.hapticFeedback);
  }

  void setMode(LuminaCameraMode mode) => state = state.copyWith(mode: mode);

  void cycleFlash() {
    final next = LuminaFlashMode
        .values[(state.flash.index + 1) % LuminaFlashMode.values.length];
    state = state.copyWith(flash: next);
  }

  void cycleAspectRatio() {
    final next = LuminaAspectRatio.values[
        (state.aspectRatio.index + 1) % LuminaAspectRatio.values.length];
    state = state.copyWith(aspectRatio: next);
    _persist();
  }

  void cycleTimer() {
    final next =
        LuminaTimer.values[(state.timer.index + 1) % LuminaTimer.values.length];
    state = state.copyWith(timer: next);
  }

  void toggleLivePhoto() {
    state = state.copyWith(livePhoto: !state.livePhoto);
    _persist();
  }

  void toggleGrid() {
    state = state.copyWith(showGrid: !state.showGrid);
    _persist();
  }

  void setShowGrid(bool v) {
    state = state.copyWith(showGrid: v);
    _persist();
  }

  void setShowLevel(bool v) {
    state = state.copyWith(showLevel: v);
    _persist();
  }

  void setMirrorFrontCamera(bool v) {
    state = state.copyWith(mirrorFrontCamera: v);
    _persist();
  }

  void setAutoSaveToGallery(bool v) {
    state = state.copyWith(autoSaveToGallery: v);
    _persist();
  }

  void setProRawMode(bool v) {
    state = state.copyWith(proRawMode: v);
    _persist();
  }

  void setHapticFeedback(bool v) {
    state = state.copyWith(hapticFeedback: v);
    _persist();
  }

  void setAspectRatio(LuminaAspectRatio ratio) {
    state = state.copyWith(aspectRatio: ratio);
    _persist();
  }

  void resetDefaults() {
    state = CameraSettingsState(lastPhotoPath: state.lastPhotoPath);
    _persist();
  }

  void setExposureEv(double ev) {
    state = state.copyWith(exposureEv: ev.clamp(-2.0, 2.0));
    _persist();
  }

  void setZoomDisplay(double z) {
    state = state.copyWith(zoomDisplay: z.clamp(0.5, 4.0));
  }

  void setFrontCamera(bool isFront) {
    state = state.copyWith(isFrontCamera: isFront);
  }

  void setLastPhotoPath(String path) {
    state = state.copyWith(lastPhotoPath: path);
  }
}

final cameraSettingsProvider =
    NotifierProvider<CameraSettingsNotifier, CameraSettingsState>(
  CameraSettingsNotifier.new,
);
