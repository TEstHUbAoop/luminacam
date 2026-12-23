import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/app_theme.dart';
import '../filters/filter_controls.dart';
import '../filters/filter_provider.dart';
import '../filters/filter_shader_view.dart';
import '../monetization/billing_service.dart';
import '../monetization/paywall_sheet.dart';
import 'enhancer_engine.dart';
import 'gallery_exporter.dart';

/// Post-capture AI Clarity, Portrait Bokeh & 60fps GPU LUT Studio.
class StudioScreen extends ConsumerStatefulWidget {
  const StudioScreen({
    super.key,
    required this.imagePath,
    this.initialPortraitMode = false,
  });

  final String imagePath;
  final bool initialPortraitMode;

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

enum _StudioTab { enhance, bokeh, styles, luts, beauty }

class _StudioScreenState extends ConsumerState<StudioScreen> {
  Uint8List? _rawBytes;
  ui.Image? _displayImage;
  bool _isProcessingPreview = false;
  bool _isExporting = false;

  // Enhancement controls
  bool _autoEnhance = false;
  bool _ultraClarity4k = false;
  bool _nightDenoise = false;
  late bool _bokehEnabled = widget.initialPortraitMode;
  double _fStop = 2.8; // f/1.4 .. f/16
  bool _rewardedAdWatermarkRemoved = false;

  // Press-and-hold Before / After comparison
  bool _showingBefore = false;
  double _splitX = 0.0;

  _StudioTab _tab = _StudioTab.enhance;
  Timer? _debounce;

  static const _fStops = [1.4, 2.0, 2.8, 4.0, 5.6, 8.0, 11.0, 16.0];

  @override
  void initState() {
    super.initState();
    _loadInitialImage();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialImage() async {
    final file = File(widget.imagePath);
    if (!await file.exists()) return;
    final bytes = await file.readAsBytes();
    _rawBytes = bytes;
    await _decodeToUiImage(bytes);
    if (_bokehEnabled) {
      _schedulePreviewRebuild();
    }
  }

  Future<void> _decodeToUiImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 2048);
    final frame = await codec.getNextFrame();
    if (mounted) {
      setState(() => _displayImage = frame.image);
    }
  }

  void _schedulePreviewRebuild() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), _rebuildPreview);
  }

  Future<void> _rebuildPreview() async {
    final raw = _rawBytes;
    if (raw == null) return;
    final beauty = ref.read(filterProvider).beauty;
    if (!_autoEnhance &&
        !_ultraClarity4k &&
        !_nightDenoise &&
        !_bokehEnabled &&
        !beauty.isActive) {
      await _decodeToUiImage(raw);
      return;
    }

    setState(() => _isProcessingPreview = true);
    try {
      final processed = await EnhancerEngine.processPreviewBytes(
        raw,
        autoEnhance: _autoEnhance,
        ultraClarity4k: _ultraClarity4k,
        nightDenoise: _nightDenoise,
        portraitBokehEnabled: _bokehEnabled,
        fStop: _fStop,
        beauty: beauty,
      );
      await _decodeToUiImage(processed);
    } finally {
      if (mounted) setState(() => _isProcessingPreview = false);
    }
  }

  Future<void> _exportToGallery() async {
    final isPro = ref.read(isProProvider);
    final filter = ref.read(filterProvider);
    final applyWatermark = !isPro && !_rewardedAdWatermarkRemoved;

    setState(() => _isExporting = true);
    try {
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}${Platform.pathSeparator}luminacam_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final file = await EnhancerEngine.processPhoto(
        EnhanceParams(
          inputPath: widget.imagePath,
          outputPath: outPath,
          styleId: filter.styleId,
          tone: filter.tone,
          color: filter.color,
          textureOverlay: filter.textureOverlay,
          lutId: filter.lutId,
          lutIntensity: filter.lutIntensity,
          beauty: filter.beauty,
          autoEnhance: _autoEnhance,
          ultraClarity4k: isPro && _ultraClarity4k,
          nightDenoise: isPro && _nightDenoise,
          portraitBokehEnabled: _bokehEnabled,
          fStop: _fStop,
          applyWatermark: applyWatermark,
          uncompressedPro: isPro,
        ),
      );

      await GalleryExporter.savePhoto(file.path);
      Haptic.medium();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isPro
                  ? 'Saved clean uncompressed photo to Camera Roll.'
                  : (applyWatermark
                      ? 'Saved to Camera Roll (Free watermark applied).'
                      : 'Saved clean photo to Camera Roll.'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _showWatermarkRemovalOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Glass(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Remove Corner Watermark',
                  style: LText.title.copyWith(fontSize: 18)),
              const SizedBox(height: 8),
              Text(
                'Watch a short rewarded ad to remove the watermark for this export, or upgrade to LuminaCam Pro for clean uncompressed exports forever.',
                style: LText.caption.copyWith(color: LColors.textDim),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: LColors.yellow,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showPaywallSheet(context,
                        reason: 'Export clean uncompressed photos without watermarks.');
                  },
                  child: const Text('Upgrade to Pro'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    setState(() => _rewardedAdWatermarkRemoved = true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Reward granted! Watermark removed for this export.'),
                      ),
                    );
                  },
                  child: const Text('Watch Rewarded Ad to Remove'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(filterProvider);
    final isPro = ref.watch(isProProvider);

    // Re-trigger Isolate preview when beauty settings change.
    ref.listen(filterProvider.select((f) => f.beauty), (_, _) {
      _schedulePreviewRebuild();
    });

    return Scaffold(
      backgroundColor: LColors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  GlassIconButton(
                    icon: CupertinoIcons.back,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  Text('Lumina Studio', style: LText.body),
                  const Spacer(),
                  if (!isPro && !_rewardedAdWatermarkRemoved)
                    GestureDetector(
                      onTap: _showWatermarkRemovalOptions,
                      child: Glass(
                        radius: 14,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Text('Remove Watermark',
                            style: LText.caption
                                .copyWith(color: LColors.yellow, fontSize: 11)),
                      ),
                    ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: LColors.yellow,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                    onPressed: _isExporting ? null : _exportToGallery,
                    icon: _isExporting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CupertinoActivityIndicator(
                                color: Colors.black, radius: 7),
                          )
                        : const Icon(CupertinoIcons.arrow_down_to_line,
                            size: 16),
                    label: Text(isPro ? 'Save Pro' : 'Save',
                        style: LText.caption.copyWith(
                            color: Colors.black, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),

            // 60fps GPU Shader Preview with Press-and-Hold Before/After Split
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_displayImage != null)
                    GestureDetector(
                      onLongPressStart: (_) {
                        Haptic.light();
                        setState(() {
                          _showingBefore = true;
                          _splitX = 1.0;
                        });
                      },
                      onLongPressEnd: (_) {
                        setState(() {
                          _showingBefore = false;
                          _splitX = 0.0;
                        });
                      },
                      onHorizontalDragUpdate: (d) {
                        final box = context.findRenderObject() as RenderBox?;
                        if (box == null) return;
                        final nx = (d.localPosition.dx / box.size.width)
                            .clamp(0.0, 1.0);
                        setState(() => _splitX = nx);
                      },
                      onDoubleTap: () => setState(() => _splitX = 0.0),
                      child: InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: LutShaderView(
                          image: _displayImage!,
                          style: filter.style,
                          lut: filter.lut,
                          intensity: filter.lutIntensity,
                          tone: filter.tone,
                          color: filter.color,
                          textureOverlay: filter.textureOverlay,
                          splitX: _splitX,
                        ),
                      ),
                    )
                  else
                    const CupertinoActivityIndicator(color: LColors.yellow),
                  if (_isProcessingPreview)
                    Positioned(
                      top: 12,
                      child: Glass(
                        radius: 16,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CupertinoActivityIndicator(
                                radius: 7, color: LColors.yellow),
                            const SizedBox(width: 8),
                            Text('Enhancing in Isolate...',
                                style: LText.caption),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: 10,
                    child: Glass(
                      radius: 14,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      child: Text(
                        _showingBefore
                            ? 'BEFORE (ORIGINAL)'
                            : (_splitX > 0.02
                                ? 'SPLIT COMPARE • DOUBLE-TAP TO RESET'
                                : 'HOLD FOR BEFORE/AFTER • DRAG TO SPLIT'),
                        style: LText.caption
                            .copyWith(fontSize: 10, color: LColors.textDim),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Active Tool Panel
            Container(
              color: const Color(0xFF0A0A0C),
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildActiveTabPanel(isPro),
                  const SizedBox(height: 10),
                  // Tab selector
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _StudioTabBtn(
                        icon: CupertinoIcons.sparkles,
                        label: 'Clarity',
                        active: _tab == _StudioTab.enhance,
                        onTap: () => setState(() => _tab = _StudioTab.enhance),
                      ),
                      _StudioTabBtn(
                        icon: CupertinoIcons.f_cursive,
                        label: 'Bokeh',
                        active: _tab == _StudioTab.bokeh,
                        onTap: () => setState(() => _tab = _StudioTab.bokeh),
                      ),
                      _StudioTabBtn(
                        icon: CupertinoIcons.slider_horizontal_below_rectangle,
                        label: 'Styles',
                        active: _tab == _StudioTab.styles,
                        onTap: () => setState(() => _tab = _StudioTab.styles),
                      ),
                      _StudioTabBtn(
                        icon: CupertinoIcons.color_filter,
                        label: 'LUTs',
                        active: _tab == _StudioTab.luts,
                        onTap: () => setState(() => _tab = _StudioTab.luts),
                      ),
                      _StudioTabBtn(
                        icon: CupertinoIcons.wand_stars,
                        label: 'Beauty',
                        active: _tab == _StudioTab.beauty,
                        onTap: () => setState(() => _tab = _StudioTab.beauty),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTabPanel(bool isPro) {
    switch (_tab) {
      case _StudioTab.enhance:
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              _EnhanceToggleTile(
                title: 'Smart HDR & Auto Enhance',
                subtitle: 'Shadow recovery, highlight roll-off & micro-contrast',
                value: _autoEnhance,
                locked: false,
                onChanged: (v) {
                  Haptic.tick();
                  setState(() => _autoEnhance = v);
                  _schedulePreviewRebuild();
                },
              ),
              const SizedBox(height: 8),
              _EnhanceToggleTile(
                title: '4K Ultra Clarity & Night Denoise',
                subtitle: 'Full-sensor Isolate sharpening & chroma noise removal',
                value: _ultraClarity4k,
                locked: !isPro,
                onChanged: (v) {
                  if (!isPro) {
                    showPaywallSheet(context,
                        reason: 'Unlock 4K Ultra Clarity & Night Denoise with Pro');
                    return;
                  }
                  Haptic.tick();
                  setState(() {
                    _ultraClarity4k = v;
                    _nightDenoise = v;
                  });
                  _schedulePreviewRebuild();
                },
              ),
            ],
          ),
        );

      case _StudioTab.bokeh:
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              Row(
                children: [
                  Text('Portrait Depth Bokeh', style: LText.body),
                  const Spacer(),
                  Switch.adaptive(
                    value: _bokehEnabled,
                    activeTrackColor: LColors.yellow,
                    onChanged: (v) {
                      Haptic.tick();
                      setState(() => _bokehEnabled = v);
                      _schedulePreviewRebuild();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _fStops.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final f = _fStops[i];
                    final selected = (_fStop - f).abs() < 0.05;
                    return GestureDetector(
                      onTap: () {
                        Haptic.tick();
                        setState(() {
                          _bokehEnabled = true;
                          _fStop = f;
                        });
                        _schedulePreviewRebuild();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? LColors.yellow
                              : const Color(0x1CFFFFFF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'f/${f == f.roundToDouble() ? f.round() : f}',
                          style: LText.mono.copyWith(
                            color: selected ? Colors.black : Colors.white,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );

      case _StudioTab.styles:
        return const PhotographicStylesPanel();
      case _StudioTab.luts:
        return const LutCarouselPanel();
      case _StudioTab.beauty:
        return const BeautyControlPanel();
    }
  }
}

class _EnhanceToggleTile extends StatelessWidget {
  const _EnhanceToggleTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.locked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Glass(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          if (locked)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(CupertinoIcons.lock_fill,
                  color: LColors.yellow, size: 16),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: LText.body.copyWith(fontSize: 14)),
                Text(subtitle,
                    style: LText.caption
                        .copyWith(color: LColors.textDim, fontSize: 11)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: LColors.yellow,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _StudioTabBtn extends StatelessWidget {
  const _StudioTabBtn({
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: active ? LColors.yellow : Colors.white70),
            const SizedBox(height: 3),
            Text(
              label,
              style: LText.caption.copyWith(
                fontSize: 10,
                color: active ? LColors.yellow : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
