import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/agenda_models.dart';
import '../theme/app_theme.dart';

/// Real astronomical lunar phase data used by Persona 3 Reload (S.E.E.S.)
/// header icon and background moon-progress artwork.
class PersonaLunarInfo {
  const PersonaLunarInfo({
    required this.phase,
    required this.stageIndex,
    required this.englishLabel,
    required this.indonesianLabel,
    required this.daysToFullMoon,
  });

  /// Normalized lunar cycle [0..1): 0 = New Moon, 0.5 = Full Moon.
  final double phase;

  /// Discrete 8-stage index [0..7] around the lunar cycle.
  final int stageIndex;

  /// Persona-style uppercase English label (e.g. 'FULL MOON', 'HALF MOON').
  final String englishLabel;

  /// Localized Indonesian phase name.
  final String indonesianLabel;

  /// Days remaining until the next Full Moon (0 on Full Moon).
  final int daysToFullMoon;

  static const double _synodicMonth = 29.53058867;
  static final DateTime _refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);

  factory PersonaLunarInfo.fromDate(DateTime date) {
    final days = date.toUtc().difference(_refNewMoon).inHours / 24.0;
    final mod = days % _synodicMonth;
    final p = (mod < 0 ? mod + _synodicMonth : mod) / _synodicMonth;

    final int stage;
    final String en;
    final String id;
    if (p < 0.06 || p >= 0.94) {
      stage = 0;
      en = 'NEW MOON';
      id = 'Bulan Baru';
    } else if (p < 0.22) {
      stage = 1;
      en = 'WAXING CRESCENT';
      id = 'Sabit Awal';
    } else if (p < 0.28) {
      stage = 2;
      en = 'HALF MOON';
      id = 'Kuartal Awal';
    } else if (p < 0.44) {
      stage = 3;
      en = 'WAXING GIBBOUS';
      id = 'Cembung Awal';
    } else if (p < 0.56) {
      stage = 4;
      en = 'FULL MOON';
      id = 'Purnama';
    } else if (p < 0.72) {
      stage = 5;
      en = 'WANING GIBBOUS';
      id = 'Cembung Akhir';
    } else if (p < 0.78) {
      stage = 6;
      en = 'HALF MOON';
      id = 'Kuartal Akhir';
    } else {
      stage = 7;
      en = 'WANING CRESCENT';
      id = 'Sabit Akhir';
    }

    final int daysToFull;
    if (stage == 4) {
      daysToFull = 0;
    } else {
      final delta = (0.5 - p + 1.0) % 1.0;
      daysToFull = (delta * _synodicMonth).round().clamp(1, 29);
    }

    return PersonaLunarInfo(
      phase: p,
      stageIndex: stage,
      englishLabel: en,
      indonesianLabel: id,
      daysToFullMoon: daysToFull,
    );
  }

  String get countdownBadge =>
      daysToFullMoon == 0 ? 'FULL MOON' : '$englishLabel Â· ${daysToFullMoon}D TO FULL';
}

/// Iconic Persona 5 Royal Phantom Thieves member masks rotated randomly on each
/// app launch and each switch into P5R Dark Mode.
enum PhantomThiefMask {
  joker('JOKER'),
  skull('SKULL'),
  panther('PANTHER'),
  mona('MONA'),
  fox('FOX'),
  queen('QUEEN'),
  oracle('ORACLE'),
  noir('NOIR'),
  crow('CROW'),
  violet('VIOLET');

  const PhantomThiefMask(this.codename);

  final String codename;
}

/// Picks a random Phantom Thief mask, avoiding [exclude] so switching themes
/// always reveals a fresh member mask.
PhantomThiefMask randomPhantomMask({
  PhantomThiefMask? exclude,
  math.Random? random,
}) {
  final rng = random ?? math.Random();
  final pool = exclude == null
      ? PhantomThiefMask.values
      : PhantomThiefMask.values.where((m) => m != exclude).toList();
  return pool[rng.nextInt(pool.length)];
}

/// Subtle Hobonichi-style Japanese notebook dot-grid background with live
/// Persona artwork:
/// - Tatsumi (P3R S.E.E.S.): real-time lunar phase progress disc & orbital HUD.
/// - Shibuya (P5R Phantom Thieves): random Phantom Thief member mask watermark.
class StationeryCanvasBackground extends StatelessWidget {
  const StationeryCanvasBackground({
    super.key,
    required this.child,
    this.phantomMask = PhantomThiefMask.joker,
    this.date,
  });

  final Widget child;
  final PhantomThiefMask phantomMask;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final lunar = PersonaLunarInfo.fromDate(date ?? DateTime.now());
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _NotebookDotGridPainter(
                preset: tokens.preset,
                dotColor: tokens.border.withOpacity(0.68),
                accentColor: tokens.accent,
                accentSoft: tokens.accentSoft,
                lunar: lunar,
                phantomMask: phantomMask,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _NotebookDotGridPainter extends CustomPainter {
  const _NotebookDotGridPainter({
    required this.preset,
    required this.dotColor,
    required this.accentColor,
    required this.accentSoft,
    required this.lunar,
    required this.phantomMask,
  });

  final PersonaThemePreset preset;
  final Color dotColor;
  final Color accentColor;
  final Color accentSoft;
  final PersonaLunarInfo lunar;
  final PhantomThiefMask phantomMask;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle 22dp Hobonichi stationery dot-grid batched into 1 GPU draw call.
    const step = 22.0;
    final points = <Offset>[];
    for (double y = 14; y < size.height; y += step) {
      for (double x = 14; x < size.width; x += step) {
        points.add(Offset(x, y));
      }
    }
    canvas.drawPoints(
      ui.PointMode.points,
      points,
      Paint()
        ..color = dotColor
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // 2. Theme-specific Persona background artwork (clean & legible behind cards).
    if (preset == PersonaThemePreset.tatsumi) {
      _paintSeesMoonProgress(canvas, size);
    } else {
      _paintPhantomMaskBackdrop(canvas, size);
    }
  }

  void _paintSeesMoonProgress(Canvas canvas, Size size) {
    // Giant centerpiece S.E.E.S. astronomical lunar phase disc visible cleanly
    // through translucent cards across all tabs.
    final center = Offset(size.width * 0.56, size.height * 0.44);
    final moonRadius = math.min(size.width * 0.34, 142.0);
    final orbitRadius = moonRadius + 28.0;
    final outerOrbitRadius = moonRadius + 50.0;

    // Luminous bloom around Full Moon.
    if (lunar.daysToFullMoon == 0) {
      canvas.drawCircle(
        center,
        outerOrbitRadius + 20,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            outerOrbitRadius + 20,
            [
              accentColor.withOpacity(0.24),
              accentColor.withOpacity(0.08),
              Colors.transparent,
            ],
            const [0.0, 0.55, 1.0],
          ),
      );
    }

    // Concentric S.E.E.S. orbital rings.
    canvas.drawCircle(
      center,
      orbitRadius,
      Paint()
        ..color = accentColor.withOpacity(0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      center,
      outerOrbitRadius,
      Paint()
        ..color = accentColor.withOpacity(0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Highlighted progress arc showing current position in the lunar cycle.
    final progressSweep = (lunar.phase * math.pi * 2).clamp(0.18, math.pi * 2);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: orbitRadius),
      -math.pi / 2,
      progressSweep,
      false,
      Paint()
        ..color = accentColor.withOpacity(0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    // 8 discrete lunar stage nodes around the orbit; highlight today's phase.
    for (var i = 0; i < 8; i++) {
      final angle = -math.pi / 2 + i * (math.pi * 2 / 8);
      final pt = Offset(
        center.dx + math.cos(angle) * orbitRadius,
        center.dy + math.sin(angle) * orbitRadius,
      );
      final isActive = i == lunar.stageIndex;
      if (isActive) {
        canvas.drawCircle(
          pt,
          10.0,
          Paint()..color = accentColor.withOpacity(0.22),
        );
        canvas.drawCircle(
          pt,
          5.0,
          Paint()..color = accentColor.withOpacity(0.82),
        );
      } else {
        canvas.drawCircle(
          pt,
          3.0,
          Paint()..color = accentColor.withOpacity(0.32),
        );
      }
    }

    // Large real-time lunar phase disc: dark S.E.E.S. midnight navy shadow vs
    // luminous P3R pale-gold moonlight on the illuminated side so crescents
    // never look inverted on a light canvas.
    _drawLunarDisc(
      canvas,
      center: center,
      radius: moonRadius,
      phase: lunar.phase,
      litColor: const Color(0xFFFEF08A).withOpacity(0.88),
      shadowColor: const Color(0xFF0F1D3A).withOpacity(0.28),
      outlineColor: const Color(0xFF0F1D3A).withOpacity(0.38),
      drawCraters: true,
    );

    // Crisp P3R lunar phase & countdown watermark right below the giant orbit.
    final tp = TextPainter(
      text: TextSpan(
        text: lunar.countdownBadge,
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 12.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.0,
          color: accentColor.withOpacity(0.36),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        center.dx - tp.width / 2,
        center.dy + orbitRadius + 14,
      ),
    );

    // Bottom-left S.E.E.S. cerulean water-glass shards.
    final shard1 = Path()
      ..moveTo(0, size.height * 0.77)
      ..lineTo(size.width * 0.32, size.height * 0.90)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(shard1, Paint()..color = accentSoft.withOpacity(0.75));

    final shard2 = Path()
      ..moveTo(0, size.height * 0.85)
      ..lineTo(size.width * 0.18, size.height * 0.94)
      ..lineTo(size.width * 0.08, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(shard2, Paint()..color = accentColor.withOpacity(0.16));
  }

  void _paintPhantomMaskBackdrop(Canvas canvas, Size size) {
    // 1. Diagonal calling-card crimson slash across the dark canvas.
    final diagBand = Path()
      ..moveTo(size.width * 0.50, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.24)
      ..lineTo(size.width * 0.68, size.height * 0.14)
      ..close();
    canvas.drawPath(diagBand, Paint()..color = accentColor.withOpacity(0.16));

    final bottomCut = Path()
      ..moveTo(0, size.height * 0.78)
      ..lineTo(size.width * 0.38, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(bottomCut, Paint()..color = accentColor.withOpacity(0.16));

    // 2. Giant centerpiece Phantom Thief member mask clearly visible through
    // translucent cards across the main viewport.
    final heroCenter = Offset(size.width * 0.52, size.height * 0.47);
    final maskW = math.min(size.width * 0.86, 330.0);
    final maskH = maskW * 0.66;

    // Subtle crimson aura behind the giant mask.
    canvas.drawCircle(
      heroCenter,
      maskW * 0.46,
      Paint()
        ..shader = ui.Gradient.radial(
          heroCenter,
          maskW * 0.46,
          [
            accentColor.withOpacity(0.16),
            accentColor.withOpacity(0.04),
            Colors.transparent,
          ],
          const [0.0, 0.55, 1.0],
        ),
    );

    canvas.save();
    canvas.translate(heroCenter.dx, heroCenter.dy);
    canvas.rotate(-0.13);
    _drawPhantomThiefMask(
      canvas,
      mask: phantomMask,
      size: Size(maskW, maskH),
      fillColor: accentColor.withOpacity(0.24),
      strokeColor: Colors.white.withOpacity(0.32),
      detailColor: Colors.white.withOpacity(0.28),
      cutoutColor: const Color(0xFF0A0A0E).withOpacity(0.92),
      strokeWidth: 2.5,
    );
    canvas.restore();

    // Bold slanted codename watermark below the giant mask.
    final codePainter = TextPainter(
      text: TextSpan(
        text: phantomMask.codename,
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: 5.5,
          color: Colors.white.withOpacity(0.19),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(heroCenter.dx, heroCenter.dy + maskH * 0.54);
    canvas.rotate(-0.08);
    codePainter.paint(canvas, Offset(-codePainter.width / 2, 0));
    canvas.restore();

    // Crisp accent Persona 5 stars framing the mask.
    _drawPersonaStar(
      canvas,
      Offset(size.width - 42, 62),
      22,
      Paint()..color = accentColor.withOpacity(0.26),
      tilt: -0.22,
    );
    _drawPersonaStar(
      canvas,
      Offset(size.width - 84, 38),
      11,
      Paint()..color = Colors.white.withOpacity(0.16),
      tilt: 0.18,
    );
    _drawPersonaStar(
      canvas,
      Offset(34, size.height * 0.88),
      16,
      Paint()..color = accentColor.withOpacity(0.26),
      tilt: 0.15,
    );
    _drawPersonaStar(
      canvas,
      Offset(68, size.height * 0.92),
      9,
      Paint()..color = Colors.white.withOpacity(0.15),
      tilt: -0.3,
    );
  }

  @override
  bool shouldRepaint(covariant _NotebookDotGridPainter oldDelegate) =>
      oldDelegate.preset != preset ||
      oldDelegate.dotColor != dotColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.lunar.stageIndex != lunar.stageIndex ||
      oldDelegate.lunar.daysToFullMoon != lunar.daysToFullMoon ||
      oldDelegate.phantomMask != phantomMask;
}

/// Renders an astronomical moon disc for [phase] in [0..1) using two
/// non-overlapping closed paths (lit + shadow) so crescents & gibbous phases
/// stay razor-sharp even with translucent colors.
void _drawLunarDisc(
  Canvas canvas, {
  required Offset center,
  required double radius,
  required double phase,
  required Color litColor,
  required Color shadowColor,
  required Color outlineColor,
  bool drawCraters = false,
}) {
  final top = Offset(center.dx, center.dy - radius);
  final bottom = Offset(center.dx, center.dy + radius);
  final cosVal = math.cos(phase * math.pi * 2);
  final rx = (cosVal.abs() * radius).clamp(0.0, radius);
  final isWaxing = phase < 0.5;
  final isGibbous = phase > 0.25 && phase < 0.75;

  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: radius)));

  if (phase < 0.015 || phase > 0.985) {
    // New Moon: fully shadowed disc.
    canvas.drawCircle(center, radius, Paint()..color = shadowColor);
  } else if ((phase - 0.5).abs() < 0.015) {
    // Full Moon: fully illuminated disc.
    canvas.drawCircle(center, radius, Paint()..color = litColor);
  } else {
    final circleR = Radius.circular(radius);
    final termR = Radius.elliptical(rx, radius);

    // Exact non-overlapping illuminated region path.
    final litPath = Path();
    final shadowPath = Path();

    if (isWaxing) {
      // Right limb lit (Top -> Right -> Bottom), terminator returns Bottom -> Top.
      litPath
        ..moveTo(top.dx, top.dy)
        ..arcToPoint(bottom, radius: circleR, clockwise: true);
      if (rx < 0.5) {
        litPath.lineTo(top.dx, top.dy);
      } else {
        litPath.arcToPoint(top, radius: termR, clockwise: isGibbous);
      }
      litPath.close();

      // Left limb shadowed (Bottom -> Left -> Top), terminator returns Top -> Bottom.
      shadowPath
        ..moveTo(bottom.dx, bottom.dy)
        ..arcToPoint(top, radius: circleR, clockwise: true);
      if (rx < 0.5) {
        shadowPath.lineTo(bottom.dx, bottom.dy);
      } else {
        shadowPath.arcToPoint(bottom, radius: termR, clockwise: !isGibbous);
      }
      shadowPath.close();
    } else {
      // Left limb lit (Bottom -> Left -> Top), terminator returns Top -> Bottom.
      litPath
        ..moveTo(bottom.dx, bottom.dy)
        ..arcToPoint(top, radius: circleR, clockwise: true);
      if (rx < 0.5) {
        litPath.lineTo(bottom.dx, bottom.dy);
      } else {
        litPath.arcToPoint(bottom, radius: termR, clockwise: isGibbous);
      }
      litPath.close();

      // Right limb shadowed (Top -> Right -> Bottom), terminator returns Bottom -> Top.
      shadowPath
        ..moveTo(top.dx, top.dy)
        ..arcToPoint(bottom, radius: circleR, clockwise: true);
      if (rx < 0.5) {
        shadowPath.lineTo(top.dx, top.dy);
      } else {
        shadowPath.arcToPoint(top, radius: termR, clockwise: !isGibbous);
      }
      shadowPath.close();
    }

    canvas.drawPath(shadowPath, Paint()..color = shadowColor);
    canvas.drawPath(litPath, Paint()..color = litColor);
  }

  if (drawCraters) {
    final craterPaint = Paint()..color = outlineColor.withOpacity(0.18);
    canvas.drawCircle(
      center + Offset(-radius * 0.24, -radius * 0.18),
      radius * 0.17,
      craterPaint,
    );
    canvas.drawCircle(
      center + Offset(radius * 0.22, radius * 0.20),
      radius * 0.13,
      craterPaint,
    );
    canvas.drawCircle(
      center + Offset(-radius * 0.05, radius * 0.34),
      radius * 0.09,
      craterPaint,
    );
  }
  canvas.restore();

  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25,
  );
}

/// Draws one of 10 iconic Persona 5 Royal Phantom Thieves member masks centered
/// at `(0, 0)` within [size].
void _drawPhantomThiefMask(
  Canvas canvas, {
  required PhantomThiefMask mask,
  required Size size,
  required Color fillColor,
  required Color strokeColor,
  required Color detailColor,
  required Color cutoutColor,
  double strokeWidth = 1.8,
}) {
  final w = size.width;
  final h = size.height;
  final fill = Paint()
    ..color = fillColor
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;
  final stroke = Paint()
    ..color = strokeColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  final detail = Paint()
    ..color = detailColor
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;
  final detailStroke = Paint()
    ..color = detailColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth * 0.9
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;
  final cutout = Paint()
    ..color = cutoutColor
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  canvas.save();
  canvas.translate(-w / 2, -h / 2);

  switch (mask) {
    case PhantomThiefMask.joker:
      // Sharp upswept winged white domino mask.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.26)
        ..quadraticBezierTo(w * 0.34, h * 0.06, w * 0.14, h * 0.16)
        ..lineTo(0, h * 0.06)
        ..quadraticBezierTo(w * 0.07, h * 0.48, w * 0.19, h * 0.78)
        ..quadraticBezierTo(w * 0.35, h * 0.88, w * 0.43, h * 0.70)
        ..lineTo(w * 0.50, h * 0.94)
        ..lineTo(w * 0.57, h * 0.70)
        ..quadraticBezierTo(w * 0.65, h * 0.88, w * 0.81, h * 0.78)
        ..quadraticBezierTo(w * 0.93, h * 0.48, w, h * 0.06)
        ..lineTo(w * 0.86, h * 0.16)
        ..quadraticBezierTo(w * 0.66, h * 0.06, w * 0.50, h * 0.26)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      final leftEye = Path()
        ..moveTo(w * 0.16, h * 0.35)
        ..quadraticBezierTo(w * 0.31, h * 0.32, w * 0.41, h * 0.52)
        ..quadraticBezierTo(w * 0.28, h * 0.64, w * 0.16, h * 0.35)
        ..close();
      final rightEye = Path()
        ..moveTo(w * 0.84, h * 0.35)
        ..quadraticBezierTo(w * 0.69, h * 0.32, w * 0.59, h * 0.52)
        ..quadraticBezierTo(w * 0.72, h * 0.64, w * 0.84, h * 0.35)
        ..close();
      canvas.drawPath(leftEye, cutout);
      canvas.drawPath(rightEye, cutout);
      break;

    case PhantomThiefMask.skull:
      // Ryuji's iconic jagged skull mask with wide sockets & teeth.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.06)
        ..quadraticBezierTo(w * 0.78, h * 0.06, w * 0.84, h * 0.38)
        ..lineTo(w * 0.92, h * 0.54)
        ..lineTo(w * 0.76, h * 0.66)
        ..lineTo(w * 0.72, h * 0.92)
        ..lineTo(w * 0.63, h * 0.84)
        ..lineTo(w * 0.56, h * 0.94)
        ..lineTo(w * 0.50, h * 0.85)
        ..lineTo(w * 0.44, h * 0.94)
        ..lineTo(w * 0.37, h * 0.84)
        ..lineTo(w * 0.28, h * 0.92)
        ..lineTo(w * 0.24, h * 0.66)
        ..lineTo(w * 0.08, h * 0.54)
        ..lineTo(w * 0.16, h * 0.38)
        ..quadraticBezierTo(w * 0.22, h * 0.06, w * 0.50, h * 0.06)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      // Angular eye sockets + triangular nose cavity.
      final lEye = Path()
        ..moveTo(w * 0.22, h * 0.38)
        ..lineTo(w * 0.42, h * 0.44)
        ..lineTo(w * 0.38, h * 0.59)
        ..lineTo(w * 0.24, h * 0.56)
        ..close();
      final rEye = Path()
        ..moveTo(w * 0.78, h * 0.38)
        ..lineTo(w * 0.58, h * 0.44)
        ..lineTo(w * 0.62, h * 0.59)
        ..lineTo(w * 0.76, h * 0.56)
        ..close();
      final nose = Path()
        ..moveTo(w * 0.50, h * 0.54)
        ..lineTo(w * 0.55, h * 0.69)
        ..lineTo(w * 0.45, h * 0.69)
        ..close();
      canvas.drawPath(lEye, cutout);
      canvas.drawPath(rEye, cutout);
      canvas.drawPath(nose, cutout);
      // Forehead crack detail.
      canvas.drawLine(
        Offset(w * 0.48, h * 0.12),
        Offset(w * 0.53, h * 0.24),
        detailStroke,
      );
      break;

    case PhantomThiefMask.panther:
      // Ann's pointed cat domino mask with upright ears & whisker notches.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.34)
        ..lineTo(w * 0.32, h * 0.30)
        ..lineTo(w * 0.14, h * 0.04) // sharp left cat ear
        ..lineTo(w * 0.10, h * 0.44)
        ..quadraticBezierTo(w * 0.08, h * 0.76, w * 0.32, h * 0.84)
        ..lineTo(w * 0.50, h * 0.92)
        ..lineTo(w * 0.68, h * 0.84)
        ..quadraticBezierTo(w * 0.92, h * 0.76, w * 0.90, h * 0.44)
        ..lineTo(w * 0.86, h * 0.04) // sharp right cat ear
        ..lineTo(w * 0.68, h * 0.30)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      final lEye = Path()
        ..moveTo(w * 0.20, h * 0.48)
        ..quadraticBezierTo(w * 0.32, h * 0.42, w * 0.42, h * 0.60)
        ..quadraticBezierTo(w * 0.30, h * 0.70, w * 0.20, h * 0.48)
        ..close();
      final rEye = Path()
        ..moveTo(w * 0.80, h * 0.48)
        ..quadraticBezierTo(w * 0.68, h * 0.42, w * 0.58, h * 0.60)
        ..quadraticBezierTo(w * 0.70, h * 0.70, w * 0.80, h * 0.48)
        ..close();
      canvas.drawPath(lEye, cutout);
      canvas.drawPath(rEye, cutout);
      // Whisker accents on cheeks.
      canvas.drawLine(Offset(w * 0.03, h * 0.58), Offset(w * 0.14, h * 0.61), detailStroke);
      canvas.drawLine(Offset(w * 0.04, h * 0.69), Offset(w * 0.16, h * 0.68), detailStroke);
      canvas.drawLine(Offset(w * 0.97, h * 0.58), Offset(w * 0.86, h * 0.61), detailStroke);
      canvas.drawLine(Offset(w * 0.96, h * 0.69), Offset(w * 0.84, h * 0.68), detailStroke);
      break;

    case PhantomThiefMask.mona:
      // Morgana's big-eared cat silhouette + huge round expressive eyes.
      final body = Path()
        ..moveTo(w * 0.32, h * 0.26)
        ..quadraticBezierTo(w * 0.50, h * 0.18, w * 0.68, h * 0.26)
        ..lineTo(w * 0.88, h * 0.04) // big right ear
        ..quadraticBezierTo(w * 0.96, h * 0.34, w * 0.84, h * 0.56)
        ..quadraticBezierTo(w * 0.82, h * 0.88, w * 0.50, h * 0.92)
        ..quadraticBezierTo(w * 0.18, h * 0.88, w * 0.16, h * 0.56)
        ..quadraticBezierTo(w * 0.04, h * 0.34, w * 0.12, h * 0.04) // big left ear
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.34, h * 0.56), width: w * 0.21, height: h * 0.28),
        cutout,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.66, h * 0.56), width: w * 0.21, height: h * 0.28),
        cutout,
      );
      // Small cat nose triangle.
      final nose = Path()
        ..moveTo(w * 0.46, h * 0.72)
        ..lineTo(w * 0.54, h * 0.72)
        ..lineTo(w * 0.50, h * 0.78)
        ..close();
      canvas.drawPath(nose, detail);
      break;

    case PhantomThiefMask.fox:
      // Yusuke's Kitsune (Japanese fox) mask: tall ears, tapered snout, red cheek marks.
      final body = Path()
        ..moveTo(w * 0.34, h * 0.32)
        ..quadraticBezierTo(w * 0.50, h * 0.24, w * 0.66, h * 0.32)
        ..lineTo(w * 0.80, h * 0.02) // tall right fox ear
        ..lineTo(w * 0.86, h * 0.44)
        ..quadraticBezierTo(w * 0.84, h * 0.72, w * 0.50, h * 0.96) // tapered fox snout
        ..quadraticBezierTo(w * 0.16, h * 0.72, w * 0.14, h * 0.44)
        ..lineTo(w * 0.20, h * 0.02) // tall left fox ear
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      // Sleek narrow fox-eye slits.
      final lEye = Path()
        ..moveTo(w * 0.24, h * 0.48)
        ..quadraticBezierTo(w * 0.35, h * 0.46, w * 0.44, h * 0.57)
        ..quadraticBezierTo(w * 0.33, h * 0.60, w * 0.24, h * 0.48)
        ..close();
      final rEye = Path()
        ..moveTo(w * 0.76, h * 0.48)
        ..quadraticBezierTo(w * 0.65, h * 0.46, w * 0.56, h * 0.57)
        ..quadraticBezierTo(w * 0.67, h * 0.60, w * 0.76, h * 0.48)
        ..close();
      canvas.drawPath(lEye, cutout);
      canvas.drawPath(rEye, cutout);

      // Iconic Kitsune forehead & cheek strokes.
      canvas.drawLine(Offset(w * 0.50, h * 0.31), Offset(w * 0.50, h * 0.46), detailStroke);
      canvas.drawLine(Offset(w * 0.26, h * 0.68), Offset(w * 0.38, h * 0.75), detailStroke);
      canvas.drawLine(Offset(w * 0.74, h * 0.68), Offset(w * 0.62, h * 0.75), detailStroke);
      break;

    case PhantomThiefMask.queen:
      // Makoto's armored iron visor mask with sharp geometric plates & rivets.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.12)
        ..lineTo(w * 0.88, h * 0.24)
        ..lineTo(w * 0.96, h * 0.54)
        ..lineTo(w * 0.76, h * 0.82)
        ..lineTo(w * 0.58, h * 0.74)
        ..lineTo(w * 0.50, h * 0.92)
        ..lineTo(w * 0.42, h * 0.74)
        ..lineTo(w * 0.24, h * 0.82)
        ..lineTo(w * 0.04, h * 0.54)
        ..lineTo(w * 0.12, h * 0.24)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      // Sharp V-visor eye slits.
      final lSlit = Path()
        ..moveTo(w * 0.16, h * 0.42)
        ..lineTo(w * 0.44, h * 0.50)
        ..lineTo(w * 0.40, h * 0.60)
        ..lineTo(w * 0.20, h * 0.56)
        ..close();
      final rSlit = Path()
        ..moveTo(w * 0.84, h * 0.42)
        ..lineTo(w * 0.56, h * 0.50)
        ..lineTo(w * 0.60, h * 0.60)
        ..lineTo(w * 0.80, h * 0.56)
        ..close();
      canvas.drawPath(lSlit, cutout);
      canvas.drawPath(rSlit, cutout);

      // Central metallic ridge + corner rivets.
      canvas.drawLine(Offset(w * 0.50, h * 0.15), Offset(w * 0.50, h * 0.86), detailStroke);
      for (final pt in [
        Offset(w * 0.18, h * 0.30),
        Offset(w * 0.82, h * 0.30),
        Offset(w * 0.14, h * 0.54),
        Offset(w * 0.86, h * 0.54),
      ]) {
        canvas.drawCircle(pt, 2.4, detail);
      }
      break;

    case PhantomThiefMask.oracle:
      // Futaba's futuristic wrap-around cyber hacker goggles with HUD visor.
      final body = Path()
        ..moveTo(w * 0.16, h * 0.22)
        ..quadraticBezierTo(w * 0.50, h * 0.14, w * 0.84, h * 0.22)
        ..quadraticBezierTo(w * 0.96, h * 0.28, w * 0.95, h * 0.52)
        ..quadraticBezierTo(w * 0.94, h * 0.78, w * 0.76, h * 0.82)
        ..quadraticBezierTo(w * 0.62, h * 0.84, w * 0.56, h * 0.70)
        ..quadraticBezierTo(w * 0.50, h * 0.64, w * 0.44, h * 0.70)
        ..quadraticBezierTo(w * 0.38, h * 0.84, w * 0.24, h * 0.82)
        ..quadraticBezierTo(w * 0.06, h * 0.78, w * 0.05, h * 0.52)
        ..quadraticBezierTo(w * 0.04, h * 0.28, w * 0.16, h * 0.22)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      // Wide inner cyber visor lens.
      final lens = Path()
        ..moveTo(w * 0.20, h * 0.32)
        ..quadraticBezierTo(w * 0.50, h * 0.26, w * 0.80, h * 0.32)
        ..quadraticBezierTo(w * 0.87, h * 0.38, w * 0.86, h * 0.52)
        ..quadraticBezierTo(w * 0.84, h * 0.69, w * 0.72, h * 0.72)
        ..quadraticBezierTo(w * 0.60, h * 0.72, w * 0.54, h * 0.59)
        ..quadraticBezierTo(w * 0.50, h * 0.55, w * 0.46, h * 0.59)
        ..quadraticBezierTo(w * 0.40, h * 0.72, w * 0.28, h * 0.72)
        ..quadraticBezierTo(w * 0.16, h * 0.69, w * 0.14, h * 0.52)
        ..quadraticBezierTo(w * 0.13, h * 0.38, w * 0.20, h * 0.32)
        ..close();
      canvas.drawPath(lens, cutout);

      // Diagonal visor sheen & side goggle strap brackets.
      canvas.drawLine(Offset(w * 0.24, h * 0.62), Offset(w * 0.34, h * 0.37), detailStroke);
      canvas.drawLine(Offset(w * 0.32, h * 0.64), Offset(w * 0.40, h * 0.42), detailStroke);
      canvas.drawLine(Offset(w * 0.64, h * 0.50), Offset(w * 0.78, h * 0.50), detailStroke);
      canvas.drawLine(Offset(w * 0.01, h * 0.46), Offset(w * 0.05, h * 0.46), detailStroke);
      canvas.drawLine(Offset(w * 0.01, h * 0.56), Offset(w * 0.05, h * 0.56), detailStroke);
      canvas.drawLine(Offset(w * 0.95, h * 0.46), Offset(w * 0.99, h * 0.46), detailStroke);
      canvas.drawLine(Offset(w * 0.95, h * 0.56), Offset(w * 0.99, h * 0.56), detailStroke);
      break;

    case PhantomThiefMask.noir:
      // Haru's graceful Musketeer masquerade domino mask with curved flourish.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.30)
        ..quadraticBezierTo(w * 0.34, h * 0.12, w * 0.14, h * 0.22)
        ..quadraticBezierTo(w * 0.03, h * 0.28, w * 0.06, h * 0.50)
        ..quadraticBezierTo(w * 0.10, h * 0.78, w * 0.32, h * 0.80)
        ..quadraticBezierTo(w * 0.43, h * 0.78, w * 0.50, h * 0.66)
        ..quadraticBezierTo(w * 0.57, h * 0.78, w * 0.68, h * 0.80)
        ..quadraticBezierTo(w * 0.90, h * 0.78, w * 0.94, h * 0.50)
        ..quadraticBezierTo(w * 0.97, h * 0.28, w * 0.86, h * 0.22)
        ..quadraticBezierTo(w * 0.66, h * 0.12, w * 0.50, h * 0.30)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      final lEye = Path()
        ..moveTo(w * 0.18, h * 0.46)
        ..quadraticBezierTo(w * 0.31, h * 0.34, w * 0.43, h * 0.50)
        ..quadraticBezierTo(w * 0.30, h * 0.64, w * 0.18, h * 0.46)
        ..close();
      final rEye = Path()
        ..moveTo(w * 0.82, h * 0.46)
        ..quadraticBezierTo(w * 0.69, h * 0.34, w * 0.57, h * 0.50)
        ..quadraticBezierTo(w * 0.70, h * 0.64, w * 0.82, h * 0.46)
        ..close();
      canvas.drawPath(lEye, cutout);
      canvas.drawPath(rEye, cutout);

      // Subtle Musketeer masquerade brow flourishes.
      final lFlourish = Path()
        ..moveTo(w * 0.12, h * 0.32)
        ..quadraticBezierTo(w * 0.24, h * 0.22, w * 0.36, h * 0.30);
      final rFlourish = Path()
        ..moveTo(w * 0.88, h * 0.32)
        ..quadraticBezierTo(w * 0.76, h * 0.22, w * 0.64, h * 0.30);
      canvas.drawPath(lFlourish, detailStroke);
      canvas.drawPath(rFlourish, detailStroke);
      break;

    case PhantomThiefMask.crow:
      // Akechi's iconic long-beaked sharp Tengu / Crow mask.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.14)
        ..quadraticBezierTo(w * 0.72, h * 0.06, w * 0.96, h * 0.14) // swept right wing
        ..quadraticBezierTo(w * 0.88, h * 0.46, w * 0.72, h * 0.60)
        ..lineTo(w * 0.58, h * 0.64)
        ..lineTo(w * 0.50, h * 0.98) // iconic long pointed tengu beak
        ..lineTo(w * 0.42, h * 0.64)
        ..lineTo(w * 0.28, h * 0.60)
        ..quadraticBezierTo(w * 0.12, h * 0.46, w * 0.04, h * 0.14) // swept left wing
        ..quadraticBezierTo(w * 0.28, h * 0.06, w * 0.50, h * 0.14)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      // Fierce sharp crow eye slits flanking the upper beak ridge.
      final lEye = Path()
        ..moveTo(w * 0.17, h * 0.28)
        ..lineTo(w * 0.43, h * 0.41)
        ..lineTo(w * 0.38, h * 0.51)
        ..lineTo(w * 0.21, h * 0.42)
        ..close();
      final rEye = Path()
        ..moveTo(w * 0.83, h * 0.28)
        ..lineTo(w * 0.57, h * 0.41)
        ..lineTo(w * 0.62, h * 0.51)
        ..lineTo(w * 0.79, h * 0.42)
        ..close();
      canvas.drawPath(lEye, cutout);
      canvas.drawPath(rEye, cutout);

      // Sharp vertical Tengu beak crest ridge.
      canvas.drawLine(Offset(w * 0.50, h * 0.18), Offset(w * 0.50, h * 0.94), detailStroke);
      break;

    case PhantomThiefMask.violet:
      // Kasumi's Royal domino mask with crown crest & graceful butterfly sweep.
      final body = Path()
        ..moveTo(w * 0.50, h * 0.06) // royal forehead crest
        ..lineTo(w * 0.57, h * 0.24)
        ..quadraticBezierTo(w * 0.76, h * 0.12, w * 0.98, h * 0.22)
        ..quadraticBezierTo(w * 0.90, h * 0.54, w * 0.82, h * 0.76)
        ..quadraticBezierTo(w * 0.66, h * 0.86, w * 0.56, h * 0.68)
        ..lineTo(w * 0.50, h * 0.88)
        ..lineTo(w * 0.44, h * 0.68)
        ..quadraticBezierTo(w * 0.34, h * 0.86, w * 0.18, h * 0.76)
        ..quadraticBezierTo(w * 0.10, h * 0.54, w * 0.02, h * 0.22)
        ..quadraticBezierTo(w * 0.24, h * 0.12, w * 0.43, h * 0.24)
        ..close();
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);

      final lEye = Path()
        ..moveTo(w * 0.18, h * 0.38)
        ..quadraticBezierTo(w * 0.32, h * 0.34, w * 0.42, h * 0.52)
        ..quadraticBezierTo(w * 0.29, h * 0.64, w * 0.18, h * 0.38)
        ..close();
      final rEye = Path()
        ..moveTo(w * 0.82, h * 0.38)
        ..quadraticBezierTo(w * 0.68, h * 0.34, w * 0.58, h * 0.52)
        ..quadraticBezierTo(w * 0.71, h * 0.64, w * 0.82, h * 0.38)
        ..close();
      canvas.drawPath(lEye, cutout);
      canvas.drawPath(rEye, cutout);
      break;
  }

  canvas.restore();
}

/// Real astronomical lunar phase icon inspired by Persona 3 Reload's HUD.
class PersonaMoonPhaseIcon extends StatelessWidget {
  const PersonaMoonPhaseIcon({
    super.key,
    required this.date,
    this.size = 20,
    required this.litColor,
    required this.shadowColor,
    required this.outlineColor,
  });

  final DateTime date;
  final double size;
  final Color litColor;
  final Color shadowColor;
  final Color outlineColor;

  PersonaLunarInfo get _lunar => PersonaLunarInfo.fromDate(date);

  String get phaseNameIndonesian => _lunar.indonesianLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MoonPhasePainter(
          phase: _lunar.phase,
          litColor: litColor,
          shadowColor: shadowColor,
          outlineColor: outlineColor,
        ),
      ),
    );
  }
}

class _MoonPhasePainter extends CustomPainter {
  const _MoonPhasePainter({
    required this.phase,
    required this.litColor,
    required this.shadowColor,
    required this.outlineColor,
  });

  final double phase;
  final Color litColor;
  final Color shadowColor;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    _drawLunarDisc(
      canvas,
      center: Offset(size.width / 2, size.height / 2),
      radius: size.width / 2 - 1.2,
      phase: phase,
      litColor: litColor,
      shadowColor: shadowColor,
      outlineColor: outlineColor,
    );
  }

  @override
  bool shouldRepaint(covariant _MoonPhasePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.litColor != litColor ||
      oldDelegate.shadowColor != shadowColor;
}

/// Crisp asymmetric 5-point star inspired by Persona 5 Royal's visual language.
class PersonaStarIcon extends StatelessWidget {
  const PersonaStarIcon({
    super.key,
    this.size = 18,
    required this.color,
    this.outlineColor,
    this.tilt = -0.18,
  });

  final double size;
  final Color color;
  final Color? outlineColor;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PersonaStarPainter(
          color: color,
          outlineColor: outlineColor,
          tilt: tilt,
        ),
      ),
    );
  }
}

class _PersonaStarPainter extends CustomPainter {
  const _PersonaStarPainter({
    required this.color,
    this.outlineColor,
    required this.tilt,
  });

  final Color color;
  final Color? outlineColor;
  final double tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.46;
    _drawPersonaStar(canvas, center, radius, Paint()..color = color, tilt: tilt);
    if (outlineColor != null) {
      _drawPersonaStar(
        canvas,
        center,
        radius,
        Paint()
          ..color = outlineColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15
          ..strokeJoin = StrokeJoin.miter,
        tilt: tilt,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PersonaStarPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.outlineColor != outlineColor ||
      oldDelegate.tilt != tilt;
}

void _drawPersonaStar(
  Canvas canvas,
  Offset center,
  double outerRadius,
  Paint paint, {
  double tilt = -0.18,
}) {
  final innerRadius = outerRadius * 0.42;
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? outerRadius : innerRadius;
    final angle = -math.pi / 2 + tilt + (i * math.pi / 5);
    final pt = Offset(
      center.dx + math.cos(angle) * r,
      center.dy + math.sin(angle) * r,
    );
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  path.close();
  canvas.drawPath(path, paint);
}

/// Hero surface artwork painted inside StationerySurface top-right corner:
/// - Tatsumi (P3R): layered cerulean glass/water shards + thin clock dial arc.
/// - Shibuya (P5R): pastel halftone dot matrix + crimson/sumi calling-card slash + stars.
class PersonaHeroCornerPainter extends CustomPainter {
  const PersonaHeroCornerPainter({
    required this.preset,
    required this.accent,
    required this.accentSoft,
    required this.ink,
  });

  final PersonaThemePreset preset;
  final Color accent;
  final Color accentSoft;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (preset == PersonaThemePreset.tatsumi) {
      // P3R layered diagonal water-glass shards + subtle clock arc ticks.
      final softShard = Path()
        ..moveTo(size.width * 0.14, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height * 0.96)
        ..lineTo(size.width * 0.42, size.height * 0.48)
        ..close();
      canvas.drawPath(softShard, Paint()..color = accentSoft.withOpacity(0.92));

      final midShard = Path()
        ..moveTo(size.width * 0.48, 0)
        ..lineTo(size.width * 0.78, 0)
        ..lineTo(size.width, size.height * 0.42)
        ..lineTo(size.width * 0.76, size.height * 0.66)
        ..close();
      canvas.drawPath(midShard, Paint()..color = accent.withOpacity(0.24));

      final crispSlash = Path()
        ..moveTo(size.width * 0.64, 0)
        ..lineTo(size.width * 0.76, 0)
        ..lineTo(size.width, size.height * 0.46)
        ..lineTo(size.width, size.height * 0.64)
        ..close();
      canvas.drawPath(crispSlash, Paint()..color = accent.withOpacity(0.9));

      // Delicate P3R clock dial arc in the corner.
      final dialCenter = Offset(size.width - 14, 14);
      canvas.drawCircle(
        dialCenter,
        34,
        Paint()
          ..color = ink.withOpacity(0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      final tickPaint = Paint()
        ..color = ink.withOpacity(0.32)
        ..strokeWidth = 1.3;
      for (var i = 0; i < 6; i++) {
        final a = math.pi * 0.55 + i * 0.19;
        canvas.drawLine(
          Offset(
            dialCenter.dx + math.cos(a) * 28,
            dialCenter.dy + math.sin(a) * 28,
          ),
          Offset(
            dialCenter.dx + math.cos(a) * 34,
            dialCenter.dy + math.sin(a) * 34,
          ),
          tickPaint,
        );
      }
    } else {
      // P5R Dark Mode: crimson halftone corner + crisp white & crimson calling-card slashes + stars.
      final softCut = Path()
        ..moveTo(size.width * 0.20, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width * 0.50, size.height * 0.56)
        ..close();
      canvas.drawPath(softCut, Paint()..color = accentSoft.withOpacity(0.95));

      // Comic halftone dots inside the crimson wash corner.
      final dotPaint = Paint()..color = accent.withOpacity(0.32);
      for (double y = 10; y < size.height * 0.74; y += 9) {
        for (double x = size.width * 0.34; x < size.width - 6; x += 9) {
          if (x + (size.height - y) * 0.55 > size.width * 0.70) {
            canvas.drawCircle(Offset(x, y), 1.45, dotPaint);
          }
        }
      }

      // Twin crisp off-white & velvet-crimson calling-card strips.
      final whiteStrip = Path()
        ..moveTo(size.width * 0.56, 0)
        ..lineTo(size.width * 0.63, 0)
        ..lineTo(size.width, size.height * 0.55)
        ..lineTo(size.width, size.height * 0.65)
        ..close();
      canvas.drawPath(whiteStrip, Paint()..color = ink.withOpacity(0.88));

      final crimsonStrip = Path()
        ..moveTo(size.width * 0.67, 0)
        ..lineTo(size.width * 0.80, 0)
        ..lineTo(size.width, size.height * 0.34)
        ..lineTo(size.width, size.height * 0.52)
        ..close();
      canvas.drawPath(crimsonStrip, Paint()..color = accent);

      // Pair of crisp Persona 5 stars.
      _drawPersonaStar(
        canvas,
        Offset(size.width - 28, 20),
        8.5,
        Paint()..color = Colors.white,
        tilt: -0.22,
      );
      _drawPersonaStar(
        canvas,
        Offset(size.width - 52, 16),
        5.5,
        Paint()..color = accent,
        tilt: 0.14,
      );
    }
  }

  @override
  bool shouldRepaint(covariant PersonaHeroCornerPainter oldDelegate) =>
      oldDelegate.preset != preset ||
      oldDelegate.accent != accent ||
      oldDelegate.accentSoft != accentSoft ||
      oldDelegate.ink != ink;
}

/// Clean S.E.E.S. armband-inspired micro badge (midnight navy + scarlet armband
/// stripe) for Persona 3 Reload light mode.
class SeesArmbandBadge extends StatelessWidget {
  const SeesArmbandBadge({super.key, this.label = 'S.E.E.S.'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1D3A),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: const Color(0xFF38BDF8).withOpacity(0.55),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 3,
            height: 10,
            decoration: BoxDecoration(
              color: const Color(0xFFD92638), // Authentic S.E.E.S. scarlet armband accent
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 9.5,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
          ),
        ],
      ),
    );
  }
}

/// Iconic Persona 5 Joker domino mask vector icon (sharp upswept white wing
/// silhouette, pointed nose bridge, and fierce slanted eye cutouts).
class PhantomMaskIcon extends StatelessWidget {
  const PhantomMaskIcon({
    super.key,
    this.width = 18,
    this.height = 10,
    this.maskColor = Colors.white,
    this.cutoutColor = const Color(0xFF0E0E13),
  });

  final double width;
  final double height;
  final Color maskColor;
  final Color cutoutColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _PhantomMaskPainter(
        maskColor: maskColor,
        cutoutColor: cutoutColor,
      ),
    );
  }
}

class _PhantomMaskPainter extends CustomPainter {
  const _PhantomMaskPainter({
    required this.maskColor,
    required this.cutoutColor,
  });

  final Color maskColor;
  final Color cutoutColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sharp upswept Joker domino mask silhouette.
    final mask = Path()
      ..moveTo(w * 0.50, h * 0.24) // forehead center dip
      ..quadraticBezierTo(w * 0.34, h * 0.04, w * 0.14, h * 0.14)
      ..lineTo(0, h * 0.04) // sharp left wing tip
      ..quadraticBezierTo(w * 0.07, h * 0.48, w * 0.18, h * 0.78)
      ..quadraticBezierTo(w * 0.34, h * 0.90, w * 0.43, h * 0.72)
      ..lineTo(w * 0.50, h * 0.96) // pointed nose bridge
      ..lineTo(w * 0.57, h * 0.72)
      ..quadraticBezierTo(w * 0.66, h * 0.90, w * 0.82, h * 0.78)
      ..quadraticBezierTo(w * 0.93, h * 0.48, w, h * 0.04) // sharp right wing tip
      ..lineTo(w * 0.86, h * 0.14)
      ..quadraticBezierTo(w * 0.66, h * 0.04, w * 0.50, h * 0.24)
      ..close();

    canvas.drawPath(
      mask,
      Paint()
        ..color = maskColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Fierce slanted almond eye cutouts.
    final leftEye = Path()
      ..moveTo(w * 0.17, h * 0.34)
      ..quadraticBezierTo(w * 0.31, h * 0.32, w * 0.41, h * 0.52)
      ..quadraticBezierTo(w * 0.29, h * 0.64, w * 0.17, h * 0.34)
      ..close();

    final rightEye = Path()
      ..moveTo(w * 0.83, h * 0.34)
      ..quadraticBezierTo(w * 0.69, h * 0.32, w * 0.59, h * 0.52)
      ..quadraticBezierTo(w * 0.71, h * 0.64, w * 0.83, h * 0.34)
      ..close();

    final eyePaint = Paint()
      ..color = cutoutColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(leftEye, eyePaint);
    canvas.drawPath(rightEye, eyePaint);
  }

  @override
  bool shouldRepaint(covariant _PhantomMaskPainter oldDelegate) =>
      oldDelegate.maskColor != maskColor ||
      oldDelegate.cutoutColor != cutoutColor;
}

/// P5R Phantom Thieves micro badge (obsidian black + iconic Joker domino mask
/// + crisp white calling-card border), mirroring [SeesArmbandBadge] in P3R.
class PhantomMaskBadge extends StatelessWidget {
  const PhantomMaskBadge({super.key, this.label = 'PHANTOM'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.035,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
        decoration: BoxDecoration(
          color: const Color(0xFF0D0D12),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: Colors.white.withOpacity(0.85),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(
              child: PhantomMaskIcon(
                width: 17,
                height: 10,
                maskColor: Colors.white,
                cutoutColor: Color(0xFFE61B2E),
              ),
            ),
            const SizedBox(width: 4.5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section header styled with a subtle Persona signature mark:
/// - P3R: crisp diagonal cerulean slash ticks.
/// - P5R: mini crimson 5-point star + subtle slanted ink underline accent.
class PersonaSectionHeading extends StatelessWidget {
  const PersonaSectionHeading({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isP5 = tokens.preset == PersonaThemePreset.shibuya;

    return Row(
      children: [
        ExcludeSemantics(
          child: isP5
              ? PersonaStarIcon(
                  size: 16,
                  color: tokens.accent,
                  outlineColor: tokens.ink,
                )
              : CustomPaint(
                  size: const Size(12, 16),
                  painter: _P3RSlashMarkerPainter(
                    accent: tokens.accent,
                    soft: tokens.accentSecondary,
                  ),
                ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              color: tokens.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _P3RSlashMarkerPainter extends CustomPainter {
  const _P3RSlashMarkerPainter({required this.accent, required this.soft});

  final Color accent;
  final Color soft;

  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Path()
      ..moveTo(5, 1)
      ..lineTo(9, 1)
      ..lineTo(5, size.height - 1)
      ..lineTo(1, size.height - 1)
      ..close();
    canvas.drawPath(p1, Paint()..color = accent);

    final p2 = Path()
      ..moveTo(10.5, 4)
      ..lineTo(12.5, 4)
      ..lineTo(9.5, size.height - 2)
      ..lineTo(7.5, size.height - 2)
      ..close();
    canvas.drawPath(p2, Paint()..color = soft);
  }

  @override
  bool shouldRepaint(covariant _P3RSlashMarkerPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.soft != soft;
}

/// GPU-composited Persona diagonal curtain driven by separate enter/exit
/// animations so theme rebuild work finishes completely during the covered
/// pause before frame 0 of the exit slide begins.
class PersonaThemeSlashOverlay extends StatelessWidget {
  const PersonaThemeSlashOverlay({
    super.key,
    required this.visible,
    required this.enterAnimation,
    required this.exitAnimation,
    required this.targetPreset,
  });

  final bool visible;
  final Animation<double> enterAnimation;
  final Animation<double> exitAnimation;
  final PersonaThemePreset targetPreset;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();

    final screen = MediaQuery.sizeOf(context);
    final skew = screen.height * 0.22;
    final panelWidth = screen.width + skew * 2.2;
    final travelDistance = screen.width + skew * 2.25;
    final isP5 = targetPreset == PersonaThemePreset.shibuya;

    final staticCurtain = RepaintBoundary(
      child: SizedBox(
        width: panelWidth,
        height: screen.height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _StaticPersonaCurtainPainter(
                  isP5: isP5,
                  skew: skew,
                ),
              ),
            ),
            if (isP5)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/phantom_thieves_logo.png',
                    width: 174,
                    height: 178,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                  const SizedBox(height: 10),
                  Transform.rotate(
                    angle: -0.05,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE61B2E),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: Colors.white,
                          width: 1.5,
                        ),
                      ),
                      child: const Text(
                        'PHANTOM THIEVES',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.2,
                          color: Colors.white,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              const _SeesTransitionLogo(),
          ],
        ),
      ),
    );

    return IgnorePointer(
      child: ClipRect(
        child: AnimatedBuilder(
          animation: Listenable.merge([enterAnimation, exitAnimation]),
          child: staticCurtain,
          builder: (context, child) {
            final enterP = Curves.easeOutQuart.transform(enterAnimation.value);
            final exitP = Curves.easeInOutCubic.transform(exitAnimation.value);
            final dx = (-travelDistance * (1.0 - enterP)) +
                (travelDistance * exitP);

            return OverflowBox(
              alignment: Alignment.center,
              minWidth: panelWidth,
              maxWidth: panelWidth,
              minHeight: screen.height,
              maxHeight: screen.height,
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Painted ONCE per theme toggle and cached as a GPU layer by [RepaintBoundary].
class _StaticPersonaCurtainPainter extends CustomPainter {
  const _StaticPersonaCurtainPainter({
    required this.isP5,
    required this.skew,
  });

  final bool isP5;
  final double skew;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final Color baseFill =
        isP5 ? const Color(0xFF19191E) : const Color(0xFF122347);
    final Color primaryBlade =
        isP5 ? const Color(0xFFC81E2B) : const Color(0xFF1A68E8);
    final Color lightBlade =
        isP5 ? const Color(0xFFFAF6EE) : const Color(0xFF7DD3FC);

    // Parallelogram spans full viewport cleanly when centered at dx = 0.
    final leftTop = skew;
    final rightTop = w;
    final rightBottom = w - skew;
    const leftBottom = 0.0;

    final body = Path()
      ..moveTo(leftTop, 0)
      ..lineTo(rightTop, 0)
      ..lineTo(rightBottom, h)
      ..lineTo(leftBottom, h)
      ..close();
    canvas.drawPath(body, Paint()..color = baseFill);

    // Leading right-edge Persona blade + thin highlight stripe.
    const bladeW = 28.0;
    final frontBlade = Path()
      ..moveTo(rightTop - bladeW, 0)
      ..lineTo(rightTop, 0)
      ..lineTo(rightBottom, h)
      ..lineTo(rightBottom - bladeW, h)
      ..close();
    canvas.drawPath(frontBlade, Paint()..color = primaryBlade);

    final frontHighlight = Path()
      ..moveTo(rightTop - bladeW - 7, 0)
      ..lineTo(rightTop - bladeW - 1, 0)
      ..lineTo(rightBottom - bladeW - 1, h)
      ..lineTo(rightBottom - bladeW - 7, h)
      ..close();
    canvas.drawPath(frontHighlight, Paint()..color = lightBlade);

    // Trailing left-edge Persona blade + thin highlight stripe (always present, no pop-in!).
    final backBlade = Path()
      ..moveTo(leftTop, 0)
      ..lineTo(leftTop + bladeW, 0)
      ..lineTo(leftBottom + bladeW, h)
      ..lineTo(leftBottom, h)
      ..close();
    canvas.drawPath(backBlade, Paint()..color = primaryBlade);

    final backHighlight = Path()
      ..moveTo(leftTop + bladeW + 1, 0)
      ..lineTo(leftTop + bladeW + 7, 0)
      ..lineTo(leftBottom + bladeW + 7, h)
      ..lineTo(leftBottom + bladeW + 1, h)
      ..close();
    canvas.drawPath(backHighlight, Paint()..color = lightBlade);

    // Subtle corner accent stars/rings framing the centered S.E.E.S. / Phantom logo.
    final center = Offset(w * 0.5, h * 0.5);
    if (isP5) {
      _drawPersonaStar(
        canvas,
        center + const Offset(108, -88),
        16,
        Paint()..color = lightBlade.withOpacity(0.9),
        tilt: 0.25,
      );
      _drawPersonaStar(
        canvas,
        center + const Offset(-106, 78),
        13,
        Paint()..color = primaryBlade,
        tilt: -0.35,
      );
    } else {
      canvas.drawCircle(
        center,
        106,
        Paint()
          ..color = lightBlade.withOpacity(0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(
        center,
        126,
        Paint()
          ..color = primaryBlade.withOpacity(0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StaticPersonaCurtainPainter oldDelegate) =>
      oldDelegate.isP5 != isP5 || oldDelegate.skew != skew;
}

/// Crisp Persona 3 Reload S.E.E.S. armband crest shown during the theme wipe.
class _SeesTransitionLogo extends StatelessWidget {
  const _SeesTransitionLogo();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: -0.04,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1633),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFF7DD3FC),
                width: 2.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1A68E8).withOpacity(0.45),
                  blurRadius: 22,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Authentic S.E.E.S. scarlet armband vertical bars.
                Container(
                  width: 6,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD92638),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  width: 2.5,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 14),
                const Text(
                  'S.E.E.S.',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4.5,
                    color: Colors.white,
                    height: 1.0,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'SPECIALIZED EXTRACURRICULAR EXECUTION SQUAD',
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            color: Color(0xFFBAE6FD),
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}
