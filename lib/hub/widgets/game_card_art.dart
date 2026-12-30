import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/retro_theme.dart';
import '../../games/canyon_strike/rendering/pixel_art_painter.dart';

/// Crisp octagonal arcade emblem widget for the Tanga Retro Hub header & dialogs.
class HubLogoEmblem extends StatelessWidget {
  const HubLogoEmblem({
    super.key,
    this.size = 42,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: HubLogoEmblemPainter(),
      ),
    );
  }
}

/// Procedural banner wrapper selecting the matching retro artwork for [gameId].
class GameCardBanner extends StatelessWidget {
  const GameCardBanner({
    super.key,
    required this.gameId,
    this.height = 148,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.overlay,
  });

  final String gameId;
  final double height;
  final BorderRadius borderRadius;
  final Widget? overlay;

  CustomPainter _resolvePainter() {
    switch (gameId) {
      case 'canyon_strike':
        return const CanyonWingBannerPainter();
      case 'astro_sentinel':
        return const AstroSentinelBannerPainter();
      case 'neon_breaker':
        return const NeonBreakerBannerPainter();
      default:
        return const CanyonWingBannerPainter();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CustomPaint(
              painter: _resolvePainter(),
            ),
            if (overlay != null) overlay!,
          ],
        ),
      ),
    );
  }
}

/// Octagonal crest emblem painter featuring the Canyon Wing delta-wing silhouette.
class HubLogoEmblemPainter extends CustomPainter {
  const HubLogoEmblemPainter();

  Path _octagonPath(Size size, double inset) {
    final w = size.width;
    final h = size.height;
    final cutX = (w - inset * 2) * 0.28;
    final cutY = (h - inset * 2) * 0.28;
    return Path()
      ..moveTo(inset + cutX, inset)
      ..lineTo(w - inset - cutX, inset)
      ..lineTo(w - inset, inset + cutY)
      ..lineTo(w - inset, h - inset - cutY)
      ..lineTo(w - inset - cutX, h - inset)
      ..lineTo(inset + cutX, h - inset)
      ..lineTo(inset, h - inset - cutY)
      ..lineTo(inset, inset + cutY)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final outer = _octagonPath(size, 1.2);
    final bgShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFF09101E),
        Color(0xFF17284A),
      ],
    ).createShader(Offset.zero & size);

    canvas.drawPath(outer, Paint()..shader = bgShader);

    canvas.save();
    canvas.clipPath(outer);

    final w = size.width;
    final h = size.height;

    // Canyon walls framing center
    final leftCliff = Path()
      ..moveTo(0, h * 0.28)
      ..lineTo(w * 0.24, h * 0.30)
      ..lineTo(w * 0.33, h)
      ..lineTo(0, h)
      ..close();
    final rightCliff = Path()
      ..moveTo(w, h * 0.28)
      ..lineTo(w * 0.76, h * 0.30)
      ..lineTo(w * 0.67, h)
      ..lineTo(w, h)
      ..close();

    final cliffPaint = Paint()..color = const Color(0xFF9A3412);
    canvas.drawPath(leftCliff, cliffPaint);
    canvas.drawPath(rightCliff, cliffPaint);

    // Glowing cyan river channel
    final riverPath = Path()
      ..moveTo(w * 0.42, h * 0.45)
      ..lineTo(w * 0.58, h * 0.45)
      ..lineTo(w * 0.68, h)
      ..lineTo(w * 0.32, h)
      ..close();
    canvas.drawPath(
      riverPath,
      Paint()..color = const Color.fromRGBO(34, 211, 238, 0.38),
    );

    // Ascending delta-wing emblem
    final jetPath = Path()
      ..moveTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.80, h * 0.66)
      ..lineTo(w * 0.67, h * 0.72)
      ..lineTo(w * 0.57, h * 0.63)
      ..lineTo(w * 0.50, h * 0.70)
      ..lineTo(w * 0.43, h * 0.63)
      ..lineTo(w * 0.33, h * 0.72)
      ..lineTo(w * 0.20, h * 0.66)
      ..close();
    canvas.drawPath(jetPath, Paint()..color = RetroColors.textPrimary);

    // Amber wing accents & cyan canopy
    canvas.drawLine(
      Offset(w * 0.40, h * 0.48),
      Offset(w * 0.26, h * 0.64),
      Paint()
        ..color = RetroColors.amberGold
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.6, w * 0.065),
    );
    canvas.drawLine(
      Offset(w * 0.60, h * 0.48),
      Offset(w * 0.74, h * 0.64),
      Paint()
        ..color = RetroColors.amberGold
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.6, w * 0.065),
    );

    final canopy = Path()
      ..moveTo(w * 0.50, h * 0.31)
      ..lineTo(w * 0.56, h * 0.46)
      ..lineTo(w * 0.50, h * 0.56)
      ..lineTo(w * 0.44, h * 0.46)
      ..close();
    canvas.drawPath(canopy, Paint()..color = RetroColors.neonCyan);

    canvas.restore();

    // Gradient rim stroke
    final borderShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        RetroColors.amberGlow,
        RetroColors.neonCyan,
      ],
    ).createShader(Offset.zero & size);

    canvas.drawPath(
      outer,
      Paint()
        ..shader = borderShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant HubLogoEmblemPainter oldDelegate) => false;
}

/// Flagship procedural banner art for Canyon Wing (Vadi Akıncısı).
class CanyonWingBannerPainter extends CustomPainter {
  const CanyonWingBannerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // 1. Dusk canyon sky gradient
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF070D19),
          Color(0xFF13203B),
          Color(0xFF2D1E2F),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, skyPaint);

    // 2. Retro segmented horizon sun
    final sunCenter = Offset(w * 0.52, h * 0.36);
    final sunRadius = h * 0.34;
    canvas.drawCircle(
      sunCenter,
      sunRadius * 1.45,
      Paint()..color = const Color.fromRGBO(245, 158, 11, 0.16),
    );
    canvas.save();
    final sunClip = Path()
      ..addOval(Rect.fromCircle(center: sunCenter, radius: sunRadius));
    canvas.clipPath(sunClip);
    canvas.drawRect(
      Rect.fromCircle(center: sunCenter, radius: sunRadius),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFBBF24),
            Color(0xFFF59E0B),
            Color(0xFFEA580C),
          ],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: sunRadius)),
    );
    // Retro scanline slices through lower half of sun
    final cutPaint = Paint()..color = const Color(0xFF181C32);
    for (var i = 0; i < 5; i++) {
      final cutY = sunCenter.dy + i * (sunRadius * 0.18);
      canvas.drawRect(
        Rect.fromLTWH(
          sunCenter.dx - sunRadius,
          cutY,
          sunRadius * 2,
          2.0 + i * 0.7,
        ),
        cutPaint,
      );
    }
    canvas.restore();

    // 3. Glowing cyan river winding from horizon toward foreground
    final riverPath = Path()
      ..moveTo(w * 0.43, h * 0.34)
      ..lineTo(w * 0.61, h * 0.34)
      ..lineTo(w * 0.76, h)
      ..lineTo(w * 0.24, h)
      ..close();
    canvas.drawPath(
      riverPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF083344),
            Color(0xFF0E7490),
            Color(0xFF155E75),
          ],
        ).createShader(Offset.zero & size),
    );

    // Shimmering water flow lines
    final shimmerPaint = Paint()
      ..color = const Color.fromRGBO(165, 243, 252, 0.28)
      ..strokeWidth = 1.2;
    for (var i = 1; i <= 4; i++) {
      final y = h * (0.42 + i * 0.12);
      final halfSpan = w * (0.06 + i * 0.03);
      canvas.drawLine(
        Offset(w * 0.51 - halfSpan, y),
        Offset(w * 0.51 + halfSpan * 0.6, y),
        shimmerPaint,
      );
    }

    // 4. Distant reinforced canyon bridge across the gorge
    canvas.save();
    canvas.translate(w * 0.38, h * 0.37);
    CanyonArtPainter.drawBridge(
      canvas,
      Size(w * 0.28, h * 0.11),
      width: w * 0.28,
      hp: 2,
      maxHp: 3,
    );
    canvas.restore();

    // 5. Terraced terracotta & amber canyon walls (left & right)
    final leftOuter = Path()
      ..moveTo(0, h * 0.20)
      ..lineTo(w * 0.22, h * 0.24)
      ..lineTo(w * 0.43, h * 0.34)
      ..lineTo(w * 0.35, h * 0.62)
      ..lineTo(w * 0.25, h)
      ..lineTo(0, h)
      ..close();
    final rightOuter = Path()
      ..moveTo(w, h * 0.18)
      ..lineTo(w * 0.80, h * 0.23)
      ..lineTo(w * 0.61, h * 0.34)
      ..lineTo(w * 0.68, h * 0.64)
      ..lineTo(w * 0.75, h)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(leftOuter, Paint()..color = const Color(0xFF7C2D12));
    canvas.drawPath(rightOuter, Paint()..color = const Color(0xFF7C2D12));

    // Inner darker foreground cliff ledges
    final leftLedge = Path()
      ..moveTo(0, h * 0.44)
      ..lineTo(w * 0.18, h * 0.48)
      ..lineTo(w * 0.22, h * 0.74)
      ..lineTo(w * 0.16, h)
      ..lineTo(0, h)
      ..close();
    final rightLedge = Path()
      ..moveTo(w, h * 0.42)
      ..lineTo(w * 0.82, h * 0.47)
      ..lineTo(w * 0.79, h * 0.72)
      ..lineTo(w * 0.85, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(leftLedge, Paint()..color = const Color(0xFF431407));
    canvas.drawPath(rightLedge, Paint()..color = const Color(0xFF431407));

    // Glowing amber rim highlights along canyon ridges
    final rimPaint = Paint()
      ..color = const Color.fromRGBO(245, 158, 11, 0.82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final leftRim = Path()
      ..moveTo(w * 0.22, h * 0.24)
      ..lineTo(w * 0.43, h * 0.34)
      ..lineTo(w * 0.35, h * 0.62)
      ..lineTo(w * 0.25, h);
    final rightRim = Path()
      ..moveTo(w * 0.80, h * 0.23)
      ..lineTo(w * 0.61, h * 0.34)
      ..lineTo(w * 0.68, h * 0.64)
      ..lineTo(w * 0.75, h);
    canvas.drawPath(leftRim, rimPaint);
    canvas.drawPath(rightRim, rimPaint);

    // 6. Fuel depot barge & enemy chopper in mid-ground
    canvas.save();
    canvas.translate(w * 0.34, h * 0.54);
    CanyonArtPainter.drawFuelDepot(
      canvas,
      Size(h * 0.17, h * 0.24),
      pulsePhase: 1.2,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(w * 0.58, h * 0.48);
    CanyonArtPainter.drawChopper(
      canvas,
      Size(h * 0.25, h * 0.17),
      rotorPhase: 0.7,
      facingRight: false,
    );
    canvas.restore();

    // 7. Twin plasma bolts + ascending flagship Player Jet in foreground
    for (final bx in <double>[w * 0.465, w * 0.535]) {
      canvas.save();
      canvas.translate(bx - 2.5, h * 0.46);
      CanyonArtPainter.drawPlasmaBolt(canvas, const Size(5, 14));
      canvas.restore();
    }

    final jetW = math.min(w * 0.18, h * 0.38);
    final jetH = jetW * 1.12;
    canvas.save();
    canvas.translate(w * 0.50 - jetW * 0.5, h * 0.56);
    CanyonArtPainter.drawPlayerJet(
      canvas,
      Size(jetW, jetH),
      bank: -0.18,
      thrusterPhase: 1.4,
      invincibleBlink: false,
    );
    canvas.restore();

    // Subtle bottom vignette for crisp badge readability
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.68, w, h * 0.32),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color.fromRGBO(9, 16, 30, 0.0),
            Color.fromRGBO(9, 16, 30, 0.72),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.68, w, h * 0.32)),
    );
  }

  @override
  bool shouldRepaint(covariant CanyonWingBannerPainter oldDelegate) => false;
}

/// Procedural deep-space vector defense banner for Astro Sentinel.
class AstroSentinelBannerPainter extends CustomPainter {
  const AstroSentinelBannerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Deep indigo nebula gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF070B19),
            Color(0xFF1E1B4B),
            Color(0xFF0F172A),
          ],
        ).createShader(Offset.zero & size),
    );

    // Deterministic vector starfield
    final starPaint = Paint()..color = const Color.fromRGBO(226, 232, 240, 0.65);
    const starCoords = <Offset>[
      Offset(0.12, 0.22),
      Offset(0.24, 0.14),
      Offset(0.38, 0.28),
      Offset(0.66, 0.18),
      Offset(0.82, 0.25),
      Offset(0.90, 0.54),
      Offset(0.16, 0.68),
      Offset(0.74, 0.72),
    ];
    for (final pt in starCoords) {
      canvas.drawCircle(Offset(w * pt.dx, h * pt.dy), 1.3, starPaint);
    }

    // Wireframe orbital radar rings
    final center = Offset(w * 0.50, h * 0.88);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
        center,
        h * (0.34 + i * 0.22),
        Paint()
          ..color = Color.fromRGBO(99, 102, 241, 0.42 - i * 0.09)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // Glowing cyan energy shield arc
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: h * 0.56),
      math.pi * 1.18,
      math.pi * 0.64,
      false,
      Paint()
        ..color = RetroColors.neonCyan
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.4,
    );

    // Vector defender ship in center
    final cx = w * 0.50;
    final cy = h * 0.56;
    final ship = Path()
      ..moveTo(cx, cy - h * 0.18)
      ..lineTo(cx + h * 0.18, cy + h * 0.12)
      ..lineTo(cx, cy + h * 0.04)
      ..lineTo(cx - h * 0.18, cy + h * 0.12)
      ..close();
    canvas.drawPath(ship, Paint()..color = const Color(0xFF818CF8));
    canvas.drawPath(
      ship,
      Paint()
        ..color = RetroColors.neonCyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Incoming geometric drone diamonds
    for (final droneOffset in <Offset>[
      Offset(w * 0.26, h * 0.30),
      Offset(w * 0.72, h * 0.26),
      Offset(w * 0.52, h * 0.18),
    ]) {
      final r = h * 0.07;
      final diamond = Path()
        ..moveTo(droneOffset.dx, droneOffset.dy - r)
        ..lineTo(droneOffset.dx + r, droneOffset.dy)
        ..lineTo(droneOffset.dx, droneOffset.dy + r)
        ..lineTo(droneOffset.dx - r, droneOffset.dy)
        ..close();
      canvas.drawPath(
        diamond,
        Paint()..color = const Color.fromRGBO(34, 211, 238, 0.25),
      );
      canvas.drawPath(
        diamond,
        Paint()
          ..color = RetroColors.neonCyan
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant AstroSentinelBannerPainter oldDelegate) => false;
}

/// Procedural synthwave brick-breaker banner for Neon Breaker.
class NeonBreakerBannerPainter extends CustomPainter {
  const NeonBreakerBannerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Dark synthwave magenta-navy backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF0F0A1E),
            Color(0xFF2E1035),
            Color(0xFF09101E),
          ],
        ).createShader(Offset.zero & size),
    );

    // Perspective floor grid lines
    final gridPaint = Paint()
      ..color = const Color.fromRGBO(236, 72, 153, 0.22)
      ..strokeWidth = 1.0;
    for (var i = 1; i <= 4; i++) {
      final y = h * (0.55 + i * 0.10);
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    for (var i = -3; i <= 3; i++) {
      canvas.drawLine(
        Offset(w * 0.5 + i * w * 0.08, h * 0.55),
        Offset(w * 0.5 + i * w * 0.22, h),
        gridPaint,
      );
    }

    // Rows of glowing neon energy bricks
    const rowColors = <Color>[
      Color(0xFFEC4899),
      Color(0xFFF59E0B),
      Color(0xFF22D3EE),
    ];
    const cols = 5;
    final padX = w * 0.10;
    final gap = w * 0.025;
    final brickW = (w - padX * 2 - gap * (cols - 1)) / cols;
    final brickH = h * 0.10;

    for (var r = 0; r < rowColors.length; r++) {
      for (var c = 0; c < cols; c++) {
        // Leave one broken gap for dynamic action feel
        if (r == 2 && c == 2) continue;
        final bx = padX + c * (brickW + gap);
        final by = h * 0.14 + r * (brickH + h * 0.045);
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, by, brickW, brickH),
          const Radius.circular(4),
        );
        canvas.drawRRect(rect, Paint()..color = rowColors[r]);
      }
    }

    // Rebounding plasma ball + motion trail
    final ballPos = Offset(w * 0.54, h * 0.62);
    canvas.drawLine(
      Offset(w * 0.42, h * 0.80),
      ballPos,
      Paint()
        ..color = const Color.fromRGBO(34, 211, 238, 0.45)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.0,
    );
    canvas.drawCircle(
      ballPos,
      h * 0.055,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawCircle(
      ballPos,
      h * 0.09,
      Paint()..color = const Color.fromRGBO(34, 211, 238, 0.35),
    );

    // Sleek cyber deflection paddle at bottom
    final paddleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.44, h * 0.84),
        width: w * 0.34,
        height: h * 0.085,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(paddleRect, Paint()..color = const Color(0xFFF8FAFC));
    canvas.drawRRect(
      paddleRect,
      Paint()
        ..color = const Color(0xFFEC4899)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant NeonBreakerBannerPainter oldDelegate) => false;
}
