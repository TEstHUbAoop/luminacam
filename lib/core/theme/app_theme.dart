import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LColors {
  LColors._();
  static const black = Color(0xFF000000);
  static const yellow = Color(0xFFFFD60A);
  static const red = Color(0xFFFF3B30);
  static const glass = Color(0x33FFFFFF);
  static const glassDark = Color(0x66000000);
  static const textDim = Color(0xB3FFFFFF);
}

class LText {
  LText._();
  static const _features = [FontFeature.tabularFigures()];
  static const base = TextStyle(
    fontFamily: '.SF Pro Text',
    fontFamilyFallback: ['Roboto', 'Helvetica Neue', 'Arial'],
    color: Colors.white,
    fontFeatures: _features,
    letterSpacing: -0.2,
  );
  static final caption =
      base.copyWith(fontSize: 12, fontWeight: FontWeight.w600);
  static final body = base.copyWith(fontSize: 15, fontWeight: FontWeight.w500);
  static final title = base.copyWith(fontSize: 22, fontWeight: FontWeight.w700);
  static final mono = base.copyWith(
      fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.4);
}

class Haptic {
  Haptic._();
  static void tick() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
}

ThemeData buildLuminaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: LColors.yellow,
    brightness: Brightness.dark,
  ).copyWith(
    primary: LColors.yellow,
    surface: LColors.black,
    onSurface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: LColors.black,
    canvasColor: LColors.black,
    textTheme: TextTheme(
      bodyMedium: LText.body,
      titleLarge: LText.title,
      labelSmall: LText.caption,
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: LColors.yellow,
      thumbColor: Colors.white,
      inactiveTrackColor: Color(0x33FFFFFF),
      trackHeight: 3,
    ),
    splashFactory: NoSplash.splashFactory,
  );
}

/// Translucent frosted glass container.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding = EdgeInsets.zero,
    this.blur = 24,
    this.color = LColors.glassDark,
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final double blur;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: const Color(0x22FFFFFF), width: 0.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Circular glass icon button used across the camera chrome.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.size = 40,
    this.label,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptic.tick();
        onTap();
      },
      child: SizedBox(
        width: size + 4,
        height: size + 4,
        child: Center(
          child: Glass(
            radius: size,
            color: active ? const Color(0x55FFD60A) : LColors.glassDark,
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon,
                      size: size * 0.5,
                      color: active ? LColors.yellow : Colors.white),
                  if (label != null)
                    Positioned(
                      bottom: 3,
                      child: Text(label!,
                          style: LText.caption.copyWith(
                              fontSize: 8,
                              color: active ? LColors.yellow : Colors.white)),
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
