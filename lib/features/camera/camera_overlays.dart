import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Rule-of-thirds viewfinder grid + electronic spirit level line that turns
/// Apple Camera yellow (`#FFD60A`) when level (`|tiltDeg| <= 1.5`).
class ViewfinderGuidesOverlay extends StatelessWidget {
  const ViewfinderGuidesOverlay({
    super.key,
    required this.showGrid,
    this.showLevel = true,
    this.tiltDegrees = 0.0,
  });

  final bool showGrid;
  final bool showLevel;
  final double tiltDegrees;

  @override
  Widget build(BuildContext context) {
    if (!showGrid && !showLevel) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _GuidesPainter(
          showGrid: showGrid,
          showLevel: showLevel,
          tiltDegrees: tiltDegrees,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _GuidesPainter extends CustomPainter {
  _GuidesPainter({
    required this.showGrid,
    required this.showLevel,
    required this.tiltDegrees,
  });

  final bool showGrid;
  final bool showLevel;
  final double tiltDegrees;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final p = Paint()
        ..color = const Color(0x40FFFFFF)
        ..strokeWidth = 0.7;
      for (var i = 1; i <= 2; i++) {
        final x = size.width * (i / 3);
        final y = size.height * (i / 3);
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
        canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      }
    }

    if (!showLevel) return;

    // Electronic spirit level at viewfinder center
    final isLevel = tiltDegrees.abs() <= 1.5;
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final levelColor = isLevel ? LColors.yellow : Colors.white54;
    final refPaint = Paint()
      ..color = Colors.white30
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(cx - 46, cy), Offset(cx - 28, cy), refPaint);
    canvas.drawLine(Offset(cx + 28, cy), Offset(cx + 46, cy), refPaint);

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(tiltDegrees * math.pi / 180.0);
    final barPaint = Paint()
      ..color = levelColor
      ..strokeWidth = isLevel ? 1.8 : 1.3;
    canvas.drawLine(const Offset(-24, 0), const Offset(24, 0), barPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GuidesPainter old) =>
      old.showGrid != showGrid || old.tiltDegrees != tiltDegrees;
}

/// iPhone-style tap-to-focus yellow square reticle with a vertical draggable
/// sun brightness/exposure slider (`-2.0` to `+2.0` EV).
class FocusReticleOverlay extends StatelessWidget {
  const FocusReticleOverlay({
    super.key,
    required this.position,
    required this.exposureEv,
    required this.onExposureChanged,
  });

  final Offset position;
  final double exposureEv;
  final ValueChanged<double> onExposureChanged;

  @override
  Widget build(BuildContext context) {
    const boxSize = 72.0;
    const trackH = 110.0;
    final sunFrac = (1.0 - (exposureEv + 2.0) / 4.0).clamp(0.0, 1.0);

    return Positioned(
      left: position.dx - boxSize * 0.5,
      top: position.dy - boxSize * 0.5,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: boxSize,
            height: boxSize,
            decoration: BoxDecoration(
              border: Border.all(color: LColors.yellow, width: 1.5),
            ),
            child: CustomPaint(painter: _ReticleTicksPainter()),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (d) {
              final next = (exposureEv - d.delta.dy * 0.03).clamp(-2.0, 2.0);
              onExposureChanged(next);
            },
            child: SizedBox(
              width: 34,
              height: trackH,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 1.5,
                    height: trackH,
                    color: LColors.yellow.withValues(alpha: 0.7),
                  ),
                  Positioned(
                    top: sunFrac * (trackH - 22),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.sun_max_fill,
                        color: LColors.yellow,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReticleTicksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = LColors.yellow
      ..strokeWidth = 1.4;
    const t = 5.0;
    canvas.drawLine(
        Offset(size.width / 2, 0), Offset(size.width / 2, t), p);
    canvas.drawLine(Offset(size.width / 2, size.height - t),
        Offset(size.width / 2, size.height), p);
    canvas.drawLine(
        Offset(0, size.height / 2), Offset(t, size.height / 2), p);
    canvas.drawLine(Offset(size.width - t, size.height / 2),
        Offset(size.width, size.height / 2), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Floating tactile iPhone zoom pills (`0.5x`, `1x`, `2x`, `4x`) that expand
/// into a curved focal-length dial (`13mm`, `24mm`, `48mm`, `100mm`) when dragged.
class ZoomWheelControl extends StatefulWidget {
  const ZoomWheelControl({
    super.key,
    required this.zoom,
    required this.onZoomChanged,
  });

  final double zoom; // 0.5 .. 4.0
  final ValueChanged<double> onZoomChanged;

  @override
  State<ZoomWheelControl> createState() => _ZoomWheelControlState();
}

class _ZoomWheelControlState extends State<ZoomWheelControl> {
  bool _dialExpanded = false;

  static const _presets = [
    (0.5, '0.5', '13mm'),
    (1.0, '1', '24mm'),
    (2.0, '2', '48mm'),
    (4.0, '4', '100mm'),
  ];

  String _focalLength(double z) => '${(z * 24.0).round()}mm';

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragStart: (_) {
        Haptic.tick();
        setState(() => _dialExpanded = true);
      },
      onHorizontalDragUpdate: (d) {
        final next = (widget.zoom - d.delta.dx * 0.012).clamp(0.5, 4.0);
        widget.onZoomChanged(next);
      },
      onHorizontalDragEnd: (_) {
        Future.delayed(const Duration(milliseconds: 900), () {
          if (mounted) setState(() => _dialExpanded = false);
        });
      },
      child: AnimatedCrossFade(
        duration: const Duration(milliseconds: 180),
        crossFadeState: _dialExpanded
            ? CrossFadeState.showSecond
            : CrossFadeState.showFirst,
        firstChild: Glass(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in _presets)
                GestureDetector(
                  onTap: () {
                    Haptic.tick();
                    widget.onZoomChanged(p.$1);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 34,
                    height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (widget.zoom - p.$1).abs() < 0.25
                          ? const Color(0x33FFD60A)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      (widget.zoom - p.$1).abs() < 0.25 ? '${p.$2}x' : p.$2,
                      style: LText.mono.copyWith(
                        fontSize: (widget.zoom - p.$1).abs() < 0.25 ? 11.5 : 10.5,
                        color: (widget.zoom - p.$1).abs() < 0.25
                            ? LColors.yellow
                            : Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        secondChild: Glass(
          radius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: SizedBox(
            width: 240,
            height: 54,
            child: CustomPaint(
              painter: _CurvedDialPainter(zoom: widget.zoom),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${widget.zoom.toStringAsFixed(1)}x  •  ${_focalLength(widget.zoom)}',
                    style: LText.mono.copyWith(
                      color: LColors.yellow,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurvedDialPainter extends CustomPainter {
  _CurvedDialPainter({required this.zoom});
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 2.1);
    final radius = size.height * 1.95;
    final norm = ((zoom - 0.5) / 3.5).clamp(0.0, 1.0);

    for (var i = -18; i <= 18; i++) {
      final angle = -math.pi / 2 + (i - (norm - 0.5) * 18) * 0.035;
      if (angle < -math.pi / 2 - 0.55 || angle > -math.pi / 2 + 0.55) {
        continue;
      }
      final isMajor = i % 6 == 0;
      final inner = radius - (isMajor ? 14 : 8);
      final p1 = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + inner * math.cos(angle),
        center.dy + inner * math.sin(angle),
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = isMajor ? Colors.white : Colors.white38
          ..strokeWidth = isMajor ? 1.5 : 1.0,
      );
    }

    // Yellow center needle
    canvas.drawLine(
      Offset(size.width / 2, 2),
      Offset(size.width / 2, 18),
      Paint()
        ..color = LColors.yellow
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _CurvedDialPainter old) => old.zoom != zoom;
}

/// Tactile iPhone shutter button with red morphing stop square in video mode.
class TactileShutterButton extends StatelessWidget {
  const TactileShutterButton({
    super.key,
    required this.isVideoMode,
    required this.isRecording,
    required this.onTap,
  });

  final bool isVideoMode;
  final bool isRecording;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Haptic.medium();
        onTap();
      },
      child: Container(
        width: 76,
        height: 76,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3.5),
        ),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: isRecording ? 28 : 62,
            height: isRecording ? 28 : 62,
            decoration: BoxDecoration(
              color: isVideoMode ? LColors.red : Colors.white,
              borderRadius: BorderRadius.circular(isRecording ? 7 : 31),
            ),
          ),
        ),
      ),
    );
  }
}
