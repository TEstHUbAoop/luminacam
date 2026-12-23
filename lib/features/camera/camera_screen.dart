import 'dart:async';
import 'dart:io';

import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:camerawesome/pigeon.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/app_theme.dart';
import '../enhancer/enhancer_engine.dart';
import '../enhancer/gallery_exporter.dart';
import '../filters/filter_controls.dart';
import '../filters/filter_models.dart';
import '../filters/filter_provider.dart';
import '../filters/lut_generator.dart';
import '../monetization/billing_service.dart';
import '../monetization/paywall_sheet.dart';
import 'camera_overlays.dart';
import 'camera_settings_provider.dart';

enum _ActiveDrawer { none, quickTray, styles, luts, beauty, optics }

/// Virtual optical lens presets inspired by Leica LUX & iPhone 16 Pro.
class _VirtualLens {
  const _VirtualLens({
    required this.name,
    required this.focal,
    required this.aperture,
    required this.zoom,
    required this.fStop,
    this.isPro = false,
  });

  final String name;
  final String focal;
  final String aperture;
  final double zoom;
  final double fStop;
  final bool isPro;
}

const _virtualLenses = [
  _VirtualLens(
    name: 'Fusion',
    focal: '24mm',
    aperture: 'f/1.8',
    zoom: 1.0,
    fStop: 2.8,
  ),
  _VirtualLens(
    name: 'Summilux',
    focal: '35mm',
    aperture: 'f/1.4',
    zoom: 1.5,
    fStop: 1.4,
    isPro: true,
  ),
  _VirtualLens(
    name: 'Noctilux',
    focal: '50mm',
    aperture: 'f/1.2',
    zoom: 2.1,
    fStop: 1.4,
    isPro: true,
  ),
  _VirtualLens(
    name: 'APO Tele',
    focal: '90mm',
    aperture: 'f/2.0',
    zoom: 3.7,
    fStop: 2.0,
    isPro: true,
  ),
];

/// Flagship iPhone 16 Pro × Halide × Leica LUX Camera Viewfinder.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  _ActiveDrawer _drawer = _ActiveDrawer.none;
  int _selectedLensIdx = 0;
  Offset? _focusPoint;
  Timer? _focusHideTimer;

  bool _retinaFlashActive = false;
  bool _shutterBlink = false;
  int _countdown = 0;

  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  double _baseZoom = 1.0;

  @override
  void dispose() {
    _focusHideTimer?.cancel();
    _recordTimer?.cancel();
    super.dispose();
  }

  void _toggleDrawer(_ActiveDrawer drawer) {
    Haptic.tick();
    setState(() => _drawer = _drawer == drawer ? _ActiveDrawer.none : drawer);
  }

  String _formatDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _handleShutter(CameraState state) async {
    final settings = ref.read(cameraSettingsProvider);

    if (state is VideoRecordingCameraState) {
      await state.stopRecording();
      _recordTimer?.cancel();
      if (mounted) setState(() => _isRecording = false);
      return;
    }

    if (state is VideoCameraState) {
      await state.startRecording();
      _recordSeconds = 0;
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSeconds++);
      });
      if (mounted) setState(() => _isRecording = true);
      return;
    }

    if (state is PhotoCameraState) {
      if (settings.timer.seconds > 0) {
        for (var i = settings.timer.seconds; i > 0; i--) {
          if (!mounted) return;
          Haptic.tick();
          setState(() => _countdown = i);
          await Future.delayed(const Duration(seconds: 1));
        }
        if (mounted) setState(() => _countdown = 0);
      }

      final useRetinaFlash =
          settings.isFrontCamera && settings.flash == LuminaFlashMode.on;
      if (useRetinaFlash && mounted) {
        setState(() => _retinaFlashActive = true);
        await Future.delayed(const Duration(milliseconds: 140));
      }

      if (mounted) {
        setState(() => _shutterBlink = true);
        Future.delayed(const Duration(milliseconds: 80), () {
          if (mounted) setState(() => _shutterBlink = false);
        });
      }

      try {
        final req = await state.takePhoto();
        req.when(
          single: (single) async {
            final path = single.file?.path;
            if (path != null && mounted) {
              ref.read(cameraSettingsProvider.notifier).setLastPhotoPath(path);
              if (settings.autoSaveToGallery) {
                _saveCapturedPhotoInBackground(path, settings);
              } else {
                context.push(
                  '/studio',
                  extra: {
                    'path': path,
                    'portrait': settings.mode == LuminaCameraMode.portrait,
                  },
                );
              }
            }
          },
          multiple: (_) {},
        );
      } finally {
        if (useRetinaFlash && mounted) {
          await Future.delayed(const Duration(milliseconds: 90));
          if (mounted) setState(() => _retinaFlashActive = false);
        }
      }
    }
  }

  Future<void> _saveCapturedPhotoInBackground(
    String rawPath,
    CameraSettingsState settings,
  ) async {
    try {
      final isPro = ref.read(isProProvider);
      final filter = ref.read(filterProvider);
      final lens = _virtualLenses[_selectedLensIdx];
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}${Platform.pathSeparator}lumina_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final processed = await EnhancerEngine.processPhoto(
        EnhanceParams(
          inputPath: rawPath,
          outputPath: outPath,
          styleId: filter.styleId,
          tone: filter.tone,
          color: filter.color,
          textureOverlay: filter.textureOverlay,
          lutId: filter.lutId,
          lutIntensity: filter.lutIntensity,
          beauty: filter.beauty,
          autoEnhance: isPro && settings.proRawMode,
          ultraClarity4k: isPro && settings.proRawMode,
          nightDenoise: isPro && settings.proRawMode,
          portraitBokehEnabled:
              settings.mode == LuminaCameraMode.portrait || _selectedLensIdx > 0,
          fStop: lens.fStop,
          applyWatermark: false,
          uncompressedPro: isPro,
        ),
      );
      await GalleryExporter.savePhoto(processed.path);
      if (mounted) {
        ref
            .read(cameraSettingsProvider.notifier)
            .setLastPhotoPath(processed.path);
      }
    } catch (_) {}
  }

  void _switchMode(CameraState state, LuminaCameraMode mode) {
    Haptic.tick();
    ref.read(cameraSettingsProvider.notifier).setMode(mode);
    if (mode == LuminaCameraMode.video) {
      state.setState(CaptureMode.video);
    } else {
      state.setState(CaptureMode.photo);
    }
    if (mode == LuminaCameraMode.beauty) {
      setState(() => _drawer = _ActiveDrawer.beauty);
    } else if (mode == LuminaCameraMode.portrait) {
      setState(() => _drawer = _ActiveDrawer.optics);
    } else if (_drawer == _ActiveDrawer.beauty ||
        _drawer == _ActiveDrawer.optics) {
      setState(() => _drawer = _ActiveDrawer.none);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(cameraSettingsProvider);
    final filter = ref.watch(filterProvider);
    final matrix = LutGenerator.buildPreviewColorMatrix(
      style: filter.style.recipe,
      lut: filter.lut.recipe,
      lutIntensity: filter.lutId == 'none' ? 0.0 : filter.lutIntensity,
      tone: filter.tone,
      color: filter.color,
    );

    return Scaffold(
      backgroundColor: LColors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-sensor native AVFoundation / CameraX engine with exact 1:1 framing
          ColorFiltered(
            colorFilter: ColorFilter.matrix(matrix),
            child: CameraAwesomeBuilder.custom(
              saveConfig: SaveConfig.photoAndVideo(
                initialCaptureMode: settings.mode == LuminaCameraMode.video
                    ? CaptureMode.video
                    : CaptureMode.photo,
                mirrorFrontCamera: settings.mirrorFrontCamera,
              ),
              sensorConfig: SensorConfig.single(
                sensor: Sensor.position(
                  settings.isFrontCamera
                      ? SensorPosition.front
                      : SensorPosition.back,
                ),
                flashMode: settings.flash.toAwesome(),
                aspectRatio: settings.aspectRatio.awesome,
                zoom: settings.normalizedZoom,
              ),
              previewFit: CameraPreviewFit.fitWidth,
              previewAlignment: Alignment.center,
              onMediaCaptureEvent: (event) async {
                if (event.status == MediaCaptureStatus.success &&
                    event.isVideo) {
                  event.captureRequest.when(
                    single: (s) async {
                      final path = s.file?.path;
                      if (path != null) {
                        try {
                          await GalleryExporter.saveVideo(path);
                        } catch (_) {}
                      }
                    },
                    multiple: (_) {},
                  );
                }
              },
              builder: (cameraState, preview) {
                return _buildCameraChrome(
                    context, cameraState, preview, settings, filter);
              },
            ),
          ),

          if (filter.textureOverlay == TextureOverlay.glow)
            IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    colors: [Color(0x1CFFF8E7), Colors.transparent],
                    radius: 0.9,
                  ),
                ),
              ),
            ),

          if (_retinaFlashActive)
            IgnorePointer(child: Container(color: const Color(0xFFFFF6E5))),

          if (_shutterBlink)
            IgnorePointer(child: Container(color: const Color(0xB3000000))),

          if (_countdown > 0)
            IgnorePointer(
              child: Center(
                child: Text(
                  '$_countdown',
                  style: LText.title.copyWith(
                    fontSize: 96,
                    color: LColors.yellow,
                    shadows: const [
                      Shadow(color: Colors.black87, blurRadius: 18),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraChrome(
    BuildContext context,
    CameraState cameraState,
    AnalysisPreview preview,
    CameraSettingsState settings,
    FilterState filter,
  ) {
    final camNotifier = ref.read(cameraSettingsProvider.notifier);
    final isPro = ref.watch(isProProvider);
    final activeLens = _virtualLenses[_selectedLensIdx];

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onScaleStart: (_) => _baseZoom = settings.zoomDisplay,
      onScaleUpdate: (d) {
        if ((d.scale - 1.0).abs() > 0.02) {
          final next = (_baseZoom * d.scale).clamp(0.5, 4.0);
          camNotifier.setZoomDisplay(next);
          cameraState.sensorConfig
              .setZoom(((next - 0.5) / 3.5).clamp(0.0, 1.0));
        }
      },
      onTapUp: (d) {
        Haptic.tick();
        setState(() => _focusPoint = d.localPosition);
        _focusHideTimer?.cancel();
        _focusHideTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _focusPoint = null);
        });
        final pixelSize = PreviewSize(
          width: preview.previewSize.width,
          height: preview.previewSize.height,
        );
        final flutterSize = PreviewSize(
          width: preview.rect.width,
          height: preview.rect.height,
        );
        cameraState.when(
          onPhotoMode: (p) => p.focusOnPoint(
            flutterPosition: d.localPosition,
            pixelPreviewSize: pixelSize,
            flutterPreviewSize: flutterSize,
          ),
          onVideoMode: (v) => v.focusOnPoint(
            flutterPosition: d.localPosition,
            pixelPreviewSize: pixelSize,
            flutterPreviewSize: flutterSize,
          ),
          onVideoRecordingMode: (v) => v.focusOnPoint(
            flutterPosition: d.localPosition,
            pixelPreviewSize: pixelSize,
            flutterPreviewSize: flutterSize,
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          ViewfinderGuidesOverlay(
            showGrid: settings.showGrid,
            showLevel: settings.showLevel,
          ),
          if (_focusPoint != null)
            FocusReticleOverlay(
              position: _focusPoint!,
              exposureEv: settings.exposureEv,
              onExposureChanged: (ev) {
                camNotifier.setExposureEv(ev);
                cameraState.sensorConfig
                    .setBrightness(((ev + 2.0) / 4.0).clamp(0.0, 1.0));
              },
            ),

          SafeArea(
            child: Column(
              children: [
                // Ultra-clean iPhone 16 Pro Top OLED Bar (zero clutter)
                Container(
                  color: const Color(0xCC000000),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          // Flash minimal icon
                          _MinimalTopIcon(
                            icon: settings.flash == LuminaFlashMode.off
                                ? CupertinoIcons.bolt_slash
                                : CupertinoIcons.bolt_fill,
                            active: settings.flash != LuminaFlashMode.off,
                            badge: settings.flash == LuminaFlashMode.auto
                                ? 'A'
                                : null,
                            onTap: () {
                              camNotifier.cycleFlash();
                              final updated = ref.read(cameraSettingsProvider);
                              cameraState.sensorConfig
                                  .setFlashMode(updated.flash.toAwesome());
                            },
                          ),
                          const SizedBox(width: 14),
                          // Live photo icon
                          _MinimalTopIcon(
                            icon: CupertinoIcons.smallcircle_circle,
                            active: settings.livePhoto,
                            onTap: camNotifier.toggleLivePhoto,
                          ),
                          const Spacer(),
                          // Center iPhone Chevron (^) to toggle precision quick tray
                          GestureDetector(
                            onTap: () =>
                                _toggleDrawer(_ActiveDrawer.quickTray),
                            child: Container(
                              width: 34,
                              height: 26,
                              decoration: BoxDecoration(
                                color: _drawer == _ActiveDrawer.quickTray
                                    ? const Color(0x33FFD60A)
                                    : const Color(0x1CFFFFFF),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                _drawer == _ActiveDrawer.quickTray
                                    ? CupertinoIcons.chevron_down
                                    : CupertinoIcons.chevron_up,
                                size: 15,
                                color: _drawer == _ActiveDrawer.quickTray
                                    ? LColors.yellow
                                    : Colors.white,
                              ),
                            ),
                          ),
                          const Spacer(),
                          // ProRAW 48MP / Smart HDR toggle
                          GestureDetector(
                            onTap: () {
                              Haptic.tick();
                              if (!isPro) {
                                showPaywallSheet(context,
                                    reason:
                                        'Unlock ProRAW 4K Clarity, Virtual Leica Optics & 12 Cinema LUTs');
                                return;
                              }
                              camNotifier.setProRawMode(!settings.proRawMode);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: settings.proRawMode
                                      ? LColors.yellow
                                      : Colors.white38,
                                  width: 1,
                                ),
                                color: settings.proRawMode
                                    ? const Color(0x28FFD60A)
                                    : Colors.transparent,
                              ),
                              child: Text(
                                settings.proRawMode ? 'RAW MAX' : 'RAW',
                                style: LText.mono.copyWith(
                                  fontSize: 10,
                                  letterSpacing: 0.8,
                                  color: settings.proRawMode
                                      ? LColors.yellow
                                      : Colors.white60,
                                  decoration: settings.proRawMode
                                      ? TextDecoration.none
                                      : TextDecoration.lineThrough,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          _MinimalTopIcon(
                            icon: CupertinoIcons.gear_alt,
                            active: false,
                            onTap: () => context.push('/settings'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Halide / Leica LUX Etched Optical Telemetry Strip
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${activeLens.focal}  ${activeLens.aperture}',
                            style: LText.mono.copyWith(
                              fontSize: 10,
                              color: Colors.white60,
                              letterSpacing: 0.9,
                            ),
                          ),
                          const _TelemetryDot(),
                          Text(
                            filter.style.name.toUpperCase(),
                            style: LText.mono.copyWith(
                              fontSize: 10,
                              color: filter.styleId != 'standard'
                                  ? LColors.yellow
                                  : Colors.white60,
                              letterSpacing: 0.9,
                            ),
                          ),
                          if (filter.lutId != 'none') ...[
                            const _TelemetryDot(),
                            Text(
                              filter.lut.name.toUpperCase(),
                              style: LText.mono.copyWith(
                                fontSize: 10,
                                color: LColors.yellow,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ],
                          if (settings.exposureEv.abs() > 0.05) ...[
                            const _TelemetryDot(),
                            Text(
                              '${settings.exposureEv >= 0 ? '+' : ''}${settings.exposureEv.toStringAsFixed(1)} EV',
                              style: LText.mono.copyWith(
                                fontSize: 10,
                                color: LColors.yellow,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                if (_isRecording)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: LColors.red,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _formatDuration(_recordSeconds),
                      style: LText.mono.copyWith(color: Colors.white),
                    ),
                  ),

                const Spacer(),

                // Expandable Luxury Drawer (Quick Tray / Styles / LUTs / Optics / Beauty)
                if (_drawer != _ActiveDrawer.none)
                  Padding(
                    padding:
                        const EdgeInsets.only(left: 10, right: 10, bottom: 10),
                    child: Glass(
                      radius: 24,
                      blur: 28,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: const Color(0xDB09090B),
                      child: switch (_drawer) {
                        _ActiveDrawer.quickTray =>
                          _buildQuickTray(cameraState, settings),
                        _ActiveDrawer.styles => const PhotographicStylesPanel(),
                        _ActiveDrawer.luts => const LutCarouselPanel(),
                        _ActiveDrawer.beauty => const BeautyControlPanel(),
                        _ActiveDrawer.optics =>
                          _buildVirtualOpticsBar(cameraState, isPro),
                        _ActiveDrawer.none => const SizedBox.shrink(),
                      },
                    ),
                  ),

                // Precision Pill Bar: Photographic Styles • Zoom Wheel • Cinema LUTs • Virtual Optics
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _CompactPillBtn(
                        icon: CupertinoIcons.slider_horizontal_below_rectangle,
                        active: _drawer == _ActiveDrawer.styles ||
                            filter.styleId != 'standard',
                        onTap: () => _toggleDrawer(_ActiveDrawer.styles),
                      ),
                      const SizedBox(width: 8),
                      ZoomWheelControl(
                        zoom: settings.zoomDisplay,
                        onZoomChanged: (z) {
                          camNotifier.setZoomDisplay(z);
                          cameraState.sensorConfig
                              .setZoom(((z - 0.5) / 3.5).clamp(0.0, 1.0));
                        },
                      ),
                      const SizedBox(width: 8),
                      _CompactPillBtn(
                        icon: CupertinoIcons.color_filter,
                        active: _drawer == _ActiveDrawer.luts ||
                            filter.lutId != 'none',
                        onTap: () => _toggleDrawer(_ActiveDrawer.luts),
                      ),
                      const SizedBox(width: 8),
                      _CompactPillBtn(
                        icon: CupertinoIcons.f_cursive,
                        active: _drawer == _ActiveDrawer.optics ||
                            _selectedLensIdx > 0,
                        onTap: () => _toggleDrawer(_ActiveDrawer.optics),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Pure OLED Bottom Shutter Deck
                Container(
                  color: const Color(0xE6000000),
                  padding: const EdgeInsets.only(top: 10, bottom: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final m in LuminaCameraMode.values)
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _switchMode(cameraState, m),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 13, vertical: 4),
                                child: Text(
                                  m.label,
                                  style: LText.caption.copyWith(
                                    fontSize: 12,
                                    letterSpacing: 1.0,
                                    fontWeight: settings.mode == m
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: settings.mode == m
                                        ? LColors.yellow
                                        : Colors.white54,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Bottom-left live gallery thumbnail -> opens razor-sharp Studio
                            GestureDetector(
                              onTap: () {
                                final path = settings.lastPhotoPath;
                                if (path != null && File(path).existsSync()) {
                                  context.push(
                                    '/studio',
                                    extra: {
                                      'path': path,
                                      'portrait': settings.mode ==
                                          LuminaCameraMode.portrait,
                                    },
                                  );
                                }
                              },
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(0x1CFFFFFF),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: Colors.white24, width: 1),
                                  image: settings.lastPhotoPath != null &&
                                          File(settings.lastPhotoPath!)
                                              .existsSync()
                                      ? DecorationImage(
                                          image: FileImage(
                                              File(settings.lastPhotoPath!)),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: settings.lastPhotoPath == null
                                    ? const Icon(CupertinoIcons.photo,
                                        color: Colors.white54, size: 22)
                                    : null,
                              ),
                            ),

                            TactileShutterButton(
                              isVideoMode:
                                  settings.mode == LuminaCameraMode.video,
                              isRecording: _isRecording,
                              onTap: () => _handleShutter(cameraState),
                            ),

                            GlassIconButton(
                              icon: CupertinoIcons.switch_camera_solid,
                              size: 48,
                              onTap: () async {
                                await cameraState.switchCameraSensor(
                                  aspectRatio: settings.aspectRatio.awesome,
                                );
                                final nowFront = !settings.isFrontCamera;
                                camNotifier.setFrontCamera(nowFront);
                                if (nowFront) {
                                  await CamerawesomePlugin.setMirrorFrontCamera(
                                      settings.mirrorFrontCamera);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// iPhone-style Quick Control Tray (Aspect Ratio, Timer, Exposure Reset, Grid).
  Widget _buildQuickTray(
      CameraState cameraState, CameraSettingsState settings) {
    final camNotifier = ref.read(cameraSettingsProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _TrayItem(
            icon: CupertinoIcons.crop,
            label: settings.aspectRatio.label,
            active: settings.aspectRatio != LuminaAspectRatio.ratio4x3,
            onTap: () {
              camNotifier.cycleAspectRatio();
              final updated = ref.read(cameraSettingsProvider);
              cameraState.sensorConfig
                  .setAspectRatio(updated.aspectRatio.awesome);
            },
          ),
          _TrayItem(
            icon: CupertinoIcons.timer,
            label: settings.timer.label,
            active: settings.timer != LuminaTimer.off,
            onTap: camNotifier.cycleTimer,
          ),
          _TrayItem(
            icon: CupertinoIcons.plusminus,
            label:
                '${settings.exposureEv >= 0 ? '+' : ''}${settings.exposureEv.toStringAsFixed(1)} EV',
            active: settings.exposureEv.abs() > 0.05,
            onTap: () {
              camNotifier.setExposureEv(0.0);
              cameraState.sensorConfig.setBrightness(0.5);
            },
          ),
          _TrayItem(
            icon: CupertinoIcons.grid,
            label: settings.showGrid ? 'Grid On' : 'Grid Off',
            active: settings.showGrid,
            onTap: camNotifier.toggleGrid,
          ),
        ],
      ),
    );
  }

  /// Leica LUX-inspired Virtual Optics Selector (24mm Fusion, 35mm Summilux, 50mm Noctilux, 90mm APO).
  Widget _buildVirtualOpticsBar(CameraState cameraState, bool isPro) {
    final camNotifier = ref.read(cameraSettingsProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'VIRTUAL OPTICS & APERTURE',
          style: LText.mono
              .copyWith(fontSize: 10, color: LColors.textDim, letterSpacing: 1),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: _virtualLenses.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final lens = _virtualLenses[i];
              final selected = i == _selectedLensIdx;
              final locked = lens.isPro && !isPro;
              return GestureDetector(
                onTap: () {
                  Haptic.tick();
                  if (locked) {
                    showPaywallSheet(context,
                        reason:
                            'Unlock ${lens.name} ${lens.focal} ${lens.aperture} Virtual Lens with Pro');
                    return;
                  }
                  setState(() => _selectedLensIdx = i);
                  camNotifier.setZoomDisplay(lens.zoom);
                  cameraState.sensorConfig
                      .setZoom(((lens.zoom - 0.5) / 3.5).clamp(0.0, 1.0));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 96,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0x28FFD60A)
                        : const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? LColors.yellow : Colors.white12,
                      width: selected ? 1.4 : 0.6,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (locked)
                            const Padding(
                              padding: EdgeInsets.only(right: 3),
                              child: Icon(CupertinoIcons.lock_fill,
                                  size: 10, color: LColors.yellow),
                            ),
                          Text(
                            lens.name,
                            style: LText.caption.copyWith(
                              fontSize: 11,
                              color: selected ? LColors.yellow : Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${lens.focal} ${lens.aperture}',
                        style: LText.mono.copyWith(
                          fontSize: 10,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MinimalTopIcon extends StatelessWidget {
  const _MinimalTopIcon({
    required this.icon,
    required this.active,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptic.tick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon,
                size: 21, color: active ? LColors.yellow : Colors.white),
            if (badge != null)
              Positioned(
                right: -5,
                bottom: -3,
                child: Text(
                  badge!,
                  style: LText.caption.copyWith(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: LColors.yellow,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryDot extends StatelessWidget {
  const _TelemetryDot();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: Text('•', style: TextStyle(color: Colors.white24, fontSize: 10)),
    );
  }
}

class _CompactPillBtn extends StatelessWidget {
  const _CompactPillBtn({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Glass(
        radius: 18,
        color: active ? const Color(0x38FFD60A) : LColors.glassDark,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon,
              size: 18, color: active ? LColors.yellow : Colors.white),
        ),
      ),
    );
  }
}

class _TrayItem extends StatelessWidget {
  const _TrayItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptic.tick();
        onTap();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color:
                  active ? const Color(0x33FFD60A) : const Color(0x18FFFFFF),
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? LColors.yellow : Colors.white12,
                width: 0.8,
              ),
            ),
            child: Icon(icon,
                size: 18, color: active ? LColors.yellow : Colors.white),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: LText.caption.copyWith(
              fontSize: 10.5,
              color: active ? LColors.yellow : Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}
