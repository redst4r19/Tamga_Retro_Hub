import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Procedural retro-modern vector/pixel sprite renderers for Canyon Wing.
///
/// All methods render proportionally inside `Offset.zero & size` without
/// external image assets and use `Color.fromRGBO` / `Color.withAlpha` for broad
/// Flutter 3.24-3.40 compatibility.
abstract final class CanyonArtPainter {
  /// Swept-wing retro starfighter/interceptor with cockpit canopy, amber/cyan
  /// wing stripes, smooth banking tilt, and twin animated plasma afterburners.
  static void drawPlayerJet(
    Canvas canvas,
    Size size, {
    required double bank,
    required double thrusterPhase,
    required bool invincibleBlink,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final clampedBank = bank.clamp(-1.0, 1.0).toDouble();
    final cx = w * 0.5;

    canvas.save();
    if (invincibleBlink) {
      // Translucent invincibility shimmer shield + ghosted alpha layer.
      final shieldPaint = Paint()
        ..color = const Color.fromRGBO(34, 211, 238, 0.22)
        ..style = PaintingStyle.fill;
      final shieldRimPaint = Paint()
        ..color = const Color.fromRGBO(165, 243, 252, 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, w * 0.03);
      final oval = Rect.fromLTWH(w * 0.06, h * 0.04, w * 0.88, h * 0.90);
      canvas.drawOval(oval, shieldPaint);
      canvas.drawOval(oval, shieldRimPaint);

      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = const Color.fromRGBO(255, 255, 255, 0.48),
      );
    }

    // Subtle roll tilt around center when banking left/right.
    canvas.translate(cx, h * 0.5);
    canvas.rotate(clampedBank * 0.14);
    canvas.translate(-cx, -h * 0.5);

    // Asymmetric wing span foreshortening to convey 3D roll perspective.
    final leftSpan = (1.0 - clampedBank * 0.18).clamp(0.72, 1.18);
    final rightSpan = (1.0 + clampedBank * 0.18).clamp(0.72, 1.18);

    // 1. Twin animated plasma afterburners
    final pulse = 0.5 + 0.5 * math.sin(thrusterPhase);
    final secondaryPulse = 0.5 + 0.5 * math.cos(thrusterPhase * 1.7);
    final flameLen = h * (0.20 + 0.11 * pulse);
    final innerFlameLen = flameLen * (0.58 + 0.14 * secondaryPulse);

    final outerFlamePaint = Paint()
      ..color = const Color.fromRGBO(34, 211, 238, 0.82)
      ..style = PaintingStyle.fill;
    final midFlamePaint = Paint()
      ..color = const Color.fromRGBO(245, 158, 11, 0.78)
      ..style = PaintingStyle.fill;
    final coreFlamePaint = Paint()
      ..color = const Color(0xFFF0FDFF)
      ..style = PaintingStyle.fill;

    for (final side in <double>[-1.0, 1.0]) {
      final spanScale = side < 0 ? leftSpan : rightSpan;
      final nozzleX = cx + side * w * 0.125 * spanScale;
      final nozzleY = h * 0.73;

      final outerPath = Path()
        ..moveTo(nozzleX - w * 0.065, nozzleY)
        ..lineTo(nozzleX + w * 0.065, nozzleY)
        ..lineTo(nozzleX, math.min(h * 0.99, nozzleY + flameLen))
        ..close();
      canvas.drawPath(outerPath, outerFlamePaint);

      final midPath = Path()
        ..moveTo(nozzleX - w * 0.042, nozzleY)
        ..lineTo(nozzleX + w * 0.042, nozzleY)
        ..lineTo(nozzleX, math.min(h * 0.97, nozzleY + flameLen * 0.75))
        ..close();
      canvas.drawPath(midPath, midFlamePaint);

      final corePath = Path()
        ..moveTo(nozzleX - w * 0.025, nozzleY)
        ..lineTo(nozzleX + w * 0.025, nozzleY)
        ..lineTo(nozzleX, math.min(h * 0.95, nozzleY + innerFlameLen))
        ..close();
      canvas.drawPath(corePath, coreFlamePaint);
    }

    // 2. Drop shadow silhouette
    final leftTipX = cx - w * 0.46 * leftSpan;
    final rightTipX = cx + w * 0.46 * rightSpan;
    final wingPath = Path()
      ..moveTo(cx, h * 0.04)
      ..lineTo(cx + w * 0.13 * rightSpan, h * 0.28)
      ..lineTo(rightTipX, h * 0.64)
      ..lineTo(cx + w * 0.33 * rightSpan, h * 0.73)
      ..lineTo(cx + w * 0.18 * rightSpan, h * 0.66)
      ..lineTo(cx + w * 0.16 * rightSpan, h * 0.77)
      ..lineTo(cx, h * 0.82)
      ..lineTo(cx - w * 0.16 * leftSpan, h * 0.77)
      ..lineTo(cx - w * 0.18 * leftSpan, h * 0.66)
      ..lineTo(cx - w * 0.33 * leftSpan, h * 0.73)
      ..lineTo(leftTipX, h * 0.64)
      ..lineTo(cx - w * 0.13 * leftSpan, h * 0.28)
      ..close();

    canvas.save();
    canvas.translate(0, h * 0.03);
    canvas.drawPath(
      wingPath,
      Paint()..color = const Color.fromRGBO(4, 8, 18, 0.55),
    );
    canvas.restore();

    // 3. Main swept delta wings (two-tone shaded left & right halves)
    final leftWingShade = clampedBank > 0
        ? const Color(0xFFF1F5F9)
        : const Color(0xFFCBD5E1);
    final rightWingShade = clampedBank < 0
        ? const Color(0xFFF1F5F9)
        : const Color(0xFFB8C4D4);

    final leftHalfWing = Path()
      ..moveTo(cx, h * 0.04)
      ..lineTo(cx, h * 0.82)
      ..lineTo(cx - w * 0.16 * leftSpan, h * 0.77)
      ..lineTo(cx - w * 0.18 * leftSpan, h * 0.66)
      ..lineTo(cx - w * 0.33 * leftSpan, h * 0.73)
      ..lineTo(leftTipX, h * 0.64)
      ..lineTo(cx - w * 0.13 * leftSpan, h * 0.28)
      ..close();
    canvas.drawPath(leftHalfWing, Paint()..color = leftWingShade);

    final rightHalfWing = Path()
      ..moveTo(cx, h * 0.04)
      ..lineTo(cx + w * 0.13 * rightSpan, h * 0.28)
      ..lineTo(rightTipX, h * 0.64)
      ..lineTo(cx + w * 0.33 * rightSpan, h * 0.73)
      ..lineTo(cx + w * 0.18 * rightSpan, h * 0.66)
      ..lineTo(cx + w * 0.16 * rightSpan, h * 0.77)
      ..lineTo(cx, h * 0.82)
      ..close();
    canvas.drawPath(rightHalfWing, Paint()..color = rightWingShade);

    // 4. Amber & Cyan tactical wing stripes
    final amberStripePaint = Paint()..color = const Color(0xFFF59E0B);
    final cyanStripePaint = Paint()..color = const Color(0xFF22D3EE);

    final leftAmberStripe = Path()
      ..moveTo(cx - w * 0.15 * leftSpan, h * 0.42)
      ..lineTo(cx - w * 0.40 * leftSpan, h * 0.63)
      ..lineTo(cx - w * 0.32 * leftSpan, h * 0.69)
      ..lineTo(cx - w * 0.14 * leftSpan, h * 0.52)
      ..close();
    canvas.drawPath(leftAmberStripe, amberStripePaint);

    final rightAmberStripe = Path()
      ..moveTo(cx + w * 0.15 * rightSpan, h * 0.42)
      ..lineTo(cx + w * 0.40 * rightSpan, h * 0.63)
      ..lineTo(cx + w * 0.32 * rightSpan, h * 0.69)
      ..lineTo(cx + w * 0.14 * rightSpan, h * 0.52)
      ..close();
    canvas.drawPath(rightAmberStripe, amberStripePaint);

    // Wingtip cyan running lights / plasma emitters
    canvas.drawCircle(
      Offset(leftTipX + w * 0.02, h * 0.64),
      math.max(1.4, w * 0.032),
      cyanStripePaint,
    );
    canvas.drawCircle(
      Offset(rightTipX - w * 0.02, h * 0.64),
      math.max(1.4, w * 0.032),
      cyanStripePaint,
    );

    // 5. Armored central fuselage & engine pods
    final fuselagePath = Path()
      ..moveTo(cx, h * 0.02)
      ..lineTo(cx + w * 0.12 * rightSpan, h * 0.34)
      ..lineTo(cx + w * 0.15 * rightSpan, h * 0.75)
      ..lineTo(cx, h * 0.80)
      ..lineTo(cx - w * 0.15 * leftSpan, h * 0.75)
      ..lineTo(cx - w * 0.12 * leftSpan, h * 0.34)
      ..close();
    canvas.drawPath(fuselagePath, Paint()..color = const Color(0xFFF8FAFC));

    // Dark slate spine line & twin exhaust housings
    final slatePaint = Paint()..color = const Color(0xFF334155);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(cx, h * 0.46),
        width: math.max(1.5, w * 0.045),
        height: h * 0.64,
      ),
      slatePaint,
    );
    for (final side in <double>[-1.0, 1.0]) {
      final spanScale = side < 0 ? leftSpan : rightSpan;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx + side * w * 0.125 * spanScale, h * 0.73),
            width: w * 0.10,
            height: h * 0.09,
          ),
          const Radius.circular(2),
        ),
        slatePaint,
      );
    }

    // 6. Glowing neon-cyan cockpit canopy with specular highlight
    final canopyPath = Path()
      ..moveTo(cx, h * 0.20)
      ..lineTo(cx + w * 0.075, h * 0.38)
      ..lineTo(cx, h * 0.54)
      ..lineTo(cx - w * 0.075, h * 0.38)
      ..close();
    canvas.drawPath(canopyPath, Paint()..color = const Color(0xFF06B6D4));

    final canopyInner = Path()
      ..moveTo(cx, h * 0.23)
      ..lineTo(cx + w * 0.048, h * 0.37)
      ..lineTo(cx, h * 0.49)
      ..lineTo(cx - w * 0.048, h * 0.37)
      ..close();
    canvas.drawPath(canopyInner, Paint()..color = const Color(0xFF67E8F9));

    final canopyGlint = Path()
      ..moveTo(cx - w * 0.01, h * 0.25)
      ..lineTo(cx - w * 0.042, h * 0.36)
      ..lineTo(cx - w * 0.01, h * 0.41)
      ..close();
    canvas.drawPath(canopyGlint, Paint()..color = const Color(0xFFFFFFFF));

    // Crisp outline stroke
    canvas.drawPath(
      wingPath,
      Paint()
        ..color = const Color.fromRGBO(15, 23, 42, 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.022),
    );

    if (invincibleBlink) {
      canvas.restore();
    }
    canvas.restore();
  }

  /// Armored river gunboat with turret and animated water wake.
  static void drawPatrolBoat(
    Canvas canvas,
    Size size, {
    required double wakePhase,
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    canvas.save();
    if (!facingRight) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }

    // 1. Animated water wake foam behind stern (left) and under keel
    final ripple = 0.5 + 0.5 * math.sin(wakePhase);
    final ripple2 = 0.5 + 0.5 * math.cos(wakePhase * 1.4);
    final wakePaint = Paint()
      ..color = const Color.fromRGBO(165, 243, 252, 0.62)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.4, h * 0.08);

    // Stern foam V-trails
    canvas.drawLine(
      Offset(w * (0.02 + 0.05 * ripple), h * 0.52),
      Offset(w * 0.18, h * 0.66),
      wakePaint,
    );
    canvas.drawLine(
      Offset(w * (0.04 + 0.04 * ripple2), h * 0.86),
      Offset(w * 0.20, h * 0.74),
      wakePaint,
    );
    // Bow spray arc
    canvas.drawLine(
      Offset(w * 0.82, h * 0.76),
      Offset(w * (0.94 + 0.04 * ripple), h * (0.86 + 0.05 * ripple2)),
      wakePaint,
    );

    // Waterline glow strip
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.10, h * 0.76, w * 0.80, h * 0.12),
        const Radius.circular(4),
      ),
      Paint()..color = const Color.fromRGBO(34, 211, 238, 0.34),
    );

    // 2. Armored gunboat hull (bow points right)
    final hullPath = Path()
      ..moveTo(w * 0.14, h * 0.48)
      ..lineTo(w * 0.76, h * 0.48)
      ..lineTo(w * 0.94, h * 0.56)
      ..lineTo(w * 0.84, h * 0.80)
      ..lineTo(w * 0.18, h * 0.80)
      ..close();
    canvas.drawPath(hullPath, Paint()..color = const Color(0xFF334155));

    // Upper hull armor trim & amber tactical stripe
    final deckTrim = Path()
      ..moveTo(w * 0.15, h * 0.48)
      ..lineTo(w * 0.76, h * 0.48)
      ..lineTo(w * 0.92, h * 0.56)
      ..lineTo(w * 0.88, h * 0.62)
      ..lineTo(w * 0.16, h * 0.62)
      ..close();
    canvas.drawPath(deckTrim, Paint()..color = const Color(0xFF64748B));

    canvas.drawRect(
      Rect.fromLTWH(w * 0.22, h * 0.63, w * 0.58, h * 0.06),
      Paint()..color = const Color(0xFFF59E0B),
    );

    // 3. Superstructure bridge cabin & radar mast
    final cabinPath = Path()
      ..moveTo(w * 0.30, h * 0.48)
      ..lineTo(w * 0.35, h * 0.24)
      ..lineTo(w * 0.55, h * 0.24)
      ..lineTo(w * 0.60, h * 0.48)
      ..close();
    canvas.drawPath(cabinPath, Paint()..color = const Color(0xFF94A3B8));

    // Bridge armored viewport window
    final windowPath = Path()
      ..moveTo(w * 0.45, h * 0.28)
      ..lineTo(w * 0.54, h * 0.28)
      ..lineTo(w * 0.57, h * 0.38)
      ..lineTo(w * 0.45, h * 0.38)
      ..close();
    canvas.drawPath(windowPath, Paint()..color = const Color(0xFF22D3EE));

    // Radar mast
    final mastPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = math.max(1.2, w * 0.025);
    canvas.drawLine(
      Offset(w * 0.42, h * 0.24),
      Offset(w * 0.40, h * 0.10),
      mastPaint,
    );
    canvas.drawLine(
      Offset(w * 0.35, h * 0.12),
      Offset(w * 0.46, h * 0.12),
      Paint()
        ..color = const Color(0xFFF59E0B)
        ..strokeWidth = math.max(1.4, h * 0.06),
    );

    // 4. Forward gun turret + barrel
    canvas.drawLine(
      Offset(w * 0.72, h * 0.38),
      Offset(w * 0.90, h * 0.33),
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.6, h * 0.08),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.65, h * 0.34, w * 0.13, h * 0.14),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF475569),
    );

    // Hull outline
    canvas.drawPath(
      hullPath,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.02),
    );

    canvas.restore();
  }

  /// Tactical canyon helicopter with spinning twin rotor blades and tail fin.
  static void drawChopper(
    Canvas canvas,
    Size size, {
    required double rotorPhase,
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    canvas.save();
    if (!facingRight) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }

    // 1. Landing skids
    final skidPaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.3, h * 0.055);
    canvas.drawLine(
      Offset(w * 0.40, h * 0.88),
      Offset(w * 0.78, h * 0.88),
      skidPaint,
    );
    canvas.drawLine(
      Offset(w * 0.48, h * 0.74),
      Offset(w * 0.46, h * 0.88),
      skidPaint,
    );
    canvas.drawLine(
      Offset(w * 0.68, h * 0.74),
      Offset(w * 0.70, h * 0.88),
      skidPaint,
    );

    // 2. Tail boom & stabilized tail fin (left)
    final boomPath = Path()
      ..moveTo(w * 0.40, h * 0.44)
      ..lineTo(w * 0.12, h * 0.48)
      ..lineTo(w * 0.12, h * 0.56)
      ..lineTo(w * 0.40, h * 0.62)
      ..close();
    canvas.drawPath(boomPath, Paint()..color = const Color(0xFF047857));

    final tailFin = Path()
      ..moveTo(w * 0.15, h * 0.50)
      ..lineTo(w * 0.05, h * 0.28)
      ..lineTo(w * 0.12, h * 0.28)
      ..lineTo(w * 0.20, h * 0.50)
      ..close();
    canvas.drawPath(tailFin, Paint()..color = const Color(0xFFF59E0B));

    // Spinning tail rotor blur + blades
    final tailCenter = Offset(w * 0.11, h * 0.48);
    final tailR = h * 0.16;
    canvas.drawCircle(
      tailCenter,
      tailR,
      Paint()..color = const Color.fromRGBO(226, 232, 240, 0.25),
    );
    final tailAngle = rotorPhase * 2.2;
    canvas.drawLine(
      Offset(
        tailCenter.dx - math.cos(tailAngle) * tailR,
        tailCenter.dy - math.sin(tailAngle) * tailR,
      ),
      Offset(
        tailCenter.dx + math.cos(tailAngle) * tailR,
        tailCenter.dy + math.sin(tailAngle) * tailR,
      ),
      Paint()
        ..color = const Color(0xFFF8FAFC)
        ..strokeWidth = math.max(1.2, w * 0.025),
    );

    // 3. Armored tactical fuselage pod (nose points right)
    final bodyPath = Path()
      ..moveTo(w * 0.36, h * 0.42)
      ..quadraticBezierTo(w * 0.56, h * 0.28, w * 0.78, h * 0.42)
      ..quadraticBezierTo(w * 0.94, h * 0.54, w * 0.88, h * 0.68)
      ..quadraticBezierTo(w * 0.72, h * 0.78, w * 0.44, h * 0.74)
      ..quadraticBezierTo(w * 0.32, h * 0.62, w * 0.36, h * 0.42)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = const Color(0xFF10B981));

    // Dark belly & amber hazard chevron
    final bellyPath = Path()
      ..moveTo(w * 0.39, h * 0.62)
      ..lineTo(w * 0.88, h * 0.62)
      ..quadraticBezierTo(w * 0.74, h * 0.77, w * 0.44, h * 0.74)
      ..close();
    canvas.drawPath(bellyPath, Paint()..color = const Color(0xFF064E3B));

    canvas.drawRect(
      Rect.fromLTWH(w * 0.46, h * 0.55, w * 0.20, h * 0.06),
      Paint()..color = const Color(0xFFF59E0B),
    );

    // Tinted cyan nose glass cockpit
    final cockpitPath = Path()
      ..moveTo(w * 0.66, h * 0.38)
      ..quadraticBezierTo(w * 0.83, h * 0.44, w * 0.88, h * 0.58)
      ..lineTo(w * 0.66, h * 0.58)
      ..close();
    canvas.drawPath(cockpitPath, Paint()..color = const Color(0xFF22D3EE));
    canvas.drawLine(
      Offset(w * 0.70, h * 0.42),
      Offset(w * 0.80, h * 0.49),
      Paint()
        ..color = const Color(0xFFE0F2FE)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.2, h * 0.045),
    );

    // 4. Main rotor mast & animated twin rotor blades
    final hubX = w * 0.58;
    final rotorY = h * 0.18;
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(hubX, h * 0.27),
        width: math.max(2.0, w * 0.045),
        height: h * 0.16,
      ),
      Paint()..color = const Color(0xFFCBD5E1),
    );

    // Motion blur disc oval
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(hubX, rotorY),
        width: w * 0.82,
        height: math.max(2.2, h * 0.08),
      ),
      Paint()..color = const Color.fromRGBO(203, 213, 225, 0.26),
    );

    // Twin blades modulating width via cos/sin of rotorPhase
    final bladeSpan1 = (w * 0.40) * math.cos(rotorPhase).abs().clamp(0.18, 1.0);
    final bladeSpan2 = (w * 0.40) * math.sin(rotorPhase).abs().clamp(0.18, 1.0);

    canvas.drawLine(
      Offset(hubX - bladeSpan1, rotorY - h * 0.015),
      Offset(hubX + bladeSpan1, rotorY + h * 0.015),
      Paint()
        ..color = const Color(0xFFF8FAFC)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.8, h * 0.065),
    );
    canvas.drawLine(
      Offset(hubX - bladeSpan2 * 0.7, rotorY + h * 0.015),
      Offset(hubX + bladeSpan2 * 0.7, rotorY - h * 0.015),
      Paint()
        ..color = const Color.fromRGBO(245, 158, 11, 0.82)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.4, h * 0.045),
    );
    canvas.drawCircle(
      Offset(hubX, rotorY),
      math.max(1.8, w * 0.035),
      Paint()..color = const Color(0xFF475569),
    );

    canvas.restore();
  }

  /// Sleek crimson interceptor dart crossing the canyon.
  static void drawStrikerJet(
    Canvas canvas,
    Size size, {
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    canvas.save();
    if (!facingRight) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }

    // 1. Hot amber-cyan tail exhaust plume (left)
    final plumeOuter = Path()
      ..moveTo(w * 0.16, h * 0.42)
      ..lineTo(w * 0.16, h * 0.58)
      ..lineTo(0, h * 0.50)
      ..close();
    canvas.drawPath(plumeOuter, Paint()..color = const Color(0xFFF59E0B));

    final plumeCore = Path()
      ..moveTo(w * 0.16, h * 0.46)
      ..lineTo(w * 0.16, h * 0.54)
      ..lineTo(w * 0.05, h * 0.50)
      ..close();
    canvas.drawPath(plumeCore, Paint()..color = const Color(0xFFFEF3C7));

    // 2. Sharp crimson dart airframe (nose points right)
    final dartPath = Path()
      ..moveTo(w * 0.98, h * 0.50)
      ..lineTo(w * 0.54, h * 0.34)
      ..lineTo(w * 0.24, h * 0.12)
      ..lineTo(w * 0.14, h * 0.18)
      ..lineTo(w * 0.24, h * 0.40)
      ..lineTo(w * 0.15, h * 0.43)
      ..lineTo(w * 0.15, h * 0.57)
      ..lineTo(w * 0.24, h * 0.60)
      ..lineTo(w * 0.14, h * 0.82)
      ..lineTo(w * 0.24, h * 0.88)
      ..lineTo(w * 0.54, h * 0.66)
      ..close();
    canvas.drawPath(dartPath, Paint()..color = const Color(0xFFEF4444));

    // Darker lower wing half for 3D contrast
    final lowerShade = Path()
      ..moveTo(w * 0.98, h * 0.50)
      ..lineTo(w * 0.15, h * 0.50)
      ..lineTo(w * 0.15, h * 0.57)
      ..lineTo(w * 0.24, h * 0.60)
      ..lineTo(w * 0.14, h * 0.82)
      ..lineTo(w * 0.24, h * 0.88)
      ..lineTo(w * 0.54, h * 0.66)
      ..close();
    canvas.drawPath(lowerShade, Paint()..color = const Color(0xFFB91C1C));

    // Carbon spine & glowing amber visor cockpit
    final spinePath = Path()
      ..moveTo(w * 0.92, h * 0.50)
      ..lineTo(w * 0.34, h * 0.42)
      ..lineTo(w * 0.18, h * 0.46)
      ..lineTo(w * 0.18, h * 0.54)
      ..lineTo(w * 0.34, h * 0.58)
      ..close();
    canvas.drawPath(spinePath, Paint()..color = const Color(0xFF1E293B));

    final visorPath = Path()
      ..moveTo(w * 0.78, h * 0.50)
      ..lineTo(w * 0.56, h * 0.43)
      ..lineTo(w * 0.50, h * 0.50)
      ..lineTo(w * 0.56, h * 0.57)
      ..close();
    canvas.drawPath(visorPath, Paint()..color = const Color(0xFFFBBF24));

    canvas.drawPath(
      dartPath,
      Paint()
        ..color = const Color(0xFF450A0A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, h * 0.035),
    );

    canvas.restore();
  }

  /// High-contrast amber/white floating barge with bold geometric `F` emblem
  /// and pulsing beacon glow.
  static void drawFuelDepot(
    Canvas canvas,
    Size size, {
    required double pulsePhase,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final pulse = 0.5 + 0.5 * math.sin(pulsePhase);

    // 1. Pulsing outer refuel beacon field
    final auraAlpha = (38 + (62 * pulse)).round().clamp(0, 255);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          -w * 0.06 * pulse,
          -h * 0.04 * pulse,
          w * (1.0 + 0.12 * pulse),
          h * (1.0 + 0.08 * pulse),
        ),
        const Radius.circular(10),
      ),
      Paint()..color = Color.fromARGB(auraAlpha, 245, 158, 11),
    );

    // 2. Twin lateral steel pontoons
    final pontoonPaint = Paint()..color = const Color(0xFF334155);
    final pontoonWidth = w * 0.16;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.04, h * 0.05, pontoonWidth, h * 0.90),
        const Radius.circular(5),
      ),
      pontoonPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.80, h * 0.05, pontoonWidth, h * 0.90),
        const Radius.circular(5),
      ),
      pontoonPaint,
    );

    // 3. High-contrast white & amber central fuel tank barge deck
    final deckRect = Rect.fromLTWH(w * 0.15, h * 0.10, w * 0.70, h * 0.80);
    final deckRRect = RRect.fromRectAndRadius(deckRect, const Radius.circular(7));
    canvas.drawRRect(deckRRect, Paint()..color = const Color(0xFFF8FAFC));

    // Top & bottom bold amber warning bands
    canvas.save();
    canvas.clipRRect(deckRRect);
    final amberPaint = Paint()..color = const Color(0xFFF59E0B);
    canvas.drawRect(
      Rect.fromLTWH(deckRect.left, deckRect.top, deckRect.width, h * 0.17),
      amberPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        deckRect.left,
        deckRect.bottom - h * 0.17,
        deckRect.width,
        h * 0.17,
      ),
      amberPaint,
    );
    canvas.restore();

    // Crisp dark navy inner border
    canvas.drawRRect(
      deckRRect,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, w * 0.04),
    );

    // 4. Bold geometric 'F' emblem in center (font-independent for headless tests)
    final fLeft = w * 0.36;
    final fTop = h * 0.32;
    final fWidth = w * 0.28;
    final fHeight = h * 0.36;
    final stemW = math.max(2.4, fWidth * 0.32);
    final barH = math.max(2.2, fHeight * 0.22);

    final fPath = Path()
      ..addRect(Rect.fromLTWH(fLeft, fTop, stemW, fHeight))
      ..addRect(Rect.fromLTWH(fLeft, fTop, fWidth, barH))
      ..addRect(
        Rect.fromLTWH(
          fLeft,
          fTop + (fHeight - barH) * 0.46,
          fWidth * 0.82,
          barH * 0.92,
        ),
      );
    canvas.drawPath(fPath, Paint()..color = const Color(0xFF09101E));

    // 5. Pulsing cyan/emerald corner beacon LEDs
    final beaconColor = pulse > 0.5
        ? const Color(0xFF22D3EE)
        : const Color(0xFF10B981);
    final ledRadius = math.max(1.6, w * 0.045);
    for (final pt in <Offset>[
      Offset(w * 0.23, h * 0.18),
      Offset(w * 0.77, h * 0.18),
      Offset(w * 0.23, h * 0.82),
      Offset(w * 0.77, h * 0.82),
    ]) {
      canvas.drawCircle(pt, ledRadius, Paint()..color = beaconColor);
    }
  }

  /// Reinforced steel canyon truss bridge with road stripes and glowing
  /// damageable core (flashes red/orange when damaged).
  static void drawBridge(
    Canvas canvas,
    Size size, {
    required double width,
    required int hp,
    required int maxHp,
  }) {
    final h = size.height;
    final spanWidth = width > 0 ? width : size.width;
    if (spanWidth <= 0 || h <= 0) return;

    final left = (size.width - spanWidth) * 0.5;
    final right = left + spanWidth;
    final safeMax = maxHp <= 0 ? 1 : maxHp;
    final clampedHp = hp.clamp(0, safeMax);
    final healthRatio = clampedHp / safeMax;
    final isDamaged = clampedHp < safeMax;

    // 1. Drop shadow onto river below
    canvas.drawRect(
      Rect.fromLTWH(left, h * 0.18, spanWidth, h * 0.78),
      Paint()..color = const Color.fromRGBO(4, 8, 18, 0.48),
    );

    // 2. Concrete canyon abutments on left & right banks
    final abutmentW = math.min(spanWidth * 0.11, 22.0);
    final abutmentPaint = Paint()..color = const Color(0xFF475569);
    canvas.drawRect(Rect.fromLTWH(left, 0, abutmentW, h), abutmentPaint);
    canvas.drawRect(
      Rect.fromLTWH(right - abutmentW, 0, abutmentW, h),
      abutmentPaint,
    );

    // 3. Asphalt roadway deck
    final roadTop = h * 0.18;
    final roadHeight = h * 0.64;
    canvas.drawRect(
      Rect.fromLTWH(left + abutmentW * 0.5, roadTop, spanWidth - abutmentW, roadHeight),
      Paint()..color = const Color(0xFF1E293B),
    );

    // Dashed amber road center markings
    final dashPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = math.max(1.6, h * 0.08);
    const dashLen = 12.0;
    const gapLen = 8.0;
    var dx = left + abutmentW + 6.0;
    final maxDx = right - abutmentW - 6.0;
    while (dx < maxDx) {
      final segEnd = math.min(dx + dashLen, maxDx);
      canvas.drawLine(Offset(dx, h * 0.50), Offset(segEnd, h * 0.50), dashPaint);
      dx += dashLen + gapLen;
    }

    // 4. Reinforced top & bottom steel truss girders + diagonal X-bracing
    final girderH = math.max(3.0, h * 0.16);
    final girderPaint = Paint()..color = const Color(0xFF94A3B8);
    canvas.drawRect(Rect.fromLTWH(left, 0, spanWidth, girderH), girderPaint);
    canvas.drawRect(
      Rect.fromLTWH(left, h - girderH, spanWidth, girderH),
      girderPaint,
    );

    final trussPaint = Paint()
      ..color = const Color.fromRGBO(148, 163, 184, 0.55)
      ..strokeWidth = math.max(1.0, h * 0.045);
    final bayCount = math.max(4, (spanWidth / 26.0).round());
    final bayWidth = spanWidth / bayCount;
    for (var i = 0; i < bayCount; i++) {
      final bx0 = left + i * bayWidth;
      final bx1 = bx0 + bayWidth;
      canvas.drawLine(Offset(bx0, girderH), Offset(bx1, h - girderH), trussPaint);
      canvas.drawLine(Offset(bx1, girderH), Offset(bx0, h - girderH), trussPaint);
    }

    // 5. Central armored reactor / structural core (flashes red/orange when damaged)
    final cx = left + spanWidth * 0.5;
    final cy = h * 0.50;
    final coreW = math.min(spanWidth * 0.24, 44.0);
    final coreH = h * 0.62;

    final Color coreGlowColor;
    final Color coreCenterColor;
    if (!isDamaged) {
      coreGlowColor = const Color.fromRGBO(34, 211, 238, 0.35);
      coreCenterColor = const Color(0xFF22D3EE);
    } else if (healthRatio > 0.45) {
      coreGlowColor = const Color.fromRGBO(245, 158, 11, 0.52);
      coreCenterColor = const Color(0xFFF97316);
    } else {
      coreGlowColor = const Color.fromRGBO(239, 68, 68, 0.65);
      coreCenterColor = const Color(0xFFEF4444);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: coreW * 1.32,
          height: coreH * 1.24,
        ),
        const Radius.circular(8),
      ),
      Paint()..color = coreGlowColor,
    );

    final housingRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: coreW,
      height: coreH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(housingRect, const Radius.circular(5)),
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        housingRect.deflate(math.max(2.0, coreH * 0.14)),
        const Radius.circular(3),
      ),
      Paint()..color = coreCenterColor,
    );

    // Health bar pips / structural damage fractures when hit
    if (isDamaged) {
      final crackPaint = Paint()
        ..color = const Color(0xFFEF4444)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      final crackLeft = Path()
        ..moveTo(cx - coreW * 0.5, cy)
        ..lineTo(cx - coreW * 0.9, cy - h * 0.18)
        ..lineTo(cx - coreW * 1.3, cy + h * 0.12);
      final crackRight = Path()
        ..moveTo(cx + coreW * 0.5, cy)
        ..lineTo(cx + coreW * 0.85, cy + h * 0.20)
        ..lineTo(cx + coreW * 1.25, cy - h * 0.10);
      canvas.drawPath(crackLeft, crackPaint);
      canvas.drawPath(crackRight, crackPaint);
    }
  }

  /// Bright cyan/white energy shot with soft glow core.
  static void drawPlasmaBolt(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Outer soft cyan plasma halo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(w * 0.5),
      ),
      Paint()..color = const Color.fromRGBO(34, 211, 238, 0.36),
    );

    // Mid electric cyan capsule
    final midRect = Rect.fromLTWH(w * 0.16, h * 0.06, w * 0.68, h * 0.84);
    canvas.drawRRect(
      RRect.fromRectAndRadius(midRect, Radius.circular(w * 0.36)),
      Paint()..color = const Color(0xFF22D3EE),
    );

    // Pure white-hot energy core shifted slightly toward leading tip
    final coreRect = Rect.fromLTWH(w * 0.28, h * 0.10, w * 0.44, h * 0.60);
    canvas.drawRRect(
      RRect.fromRectAndRadius(coreRect, Radius.circular(w * 0.24)),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }
}

/// Top-level convenience forwarders matching [CanyonArtPainter] static methods.
void drawPlayerJet(
  Canvas canvas,
  Size size, {
  required double bank,
  required double thrusterPhase,
  required bool invincibleBlink,
}) {
  CanyonArtPainter.drawPlayerJet(
    canvas,
    size,
    bank: bank,
    thrusterPhase: thrusterPhase,
    invincibleBlink: invincibleBlink,
  );
}

void drawPatrolBoat(
  Canvas canvas,
  Size size, {
  required double wakePhase,
  required bool facingRight,
}) {
  CanyonArtPainter.drawPatrolBoat(
    canvas,
    size,
    wakePhase: wakePhase,
    facingRight: facingRight,
  );
}

void drawChopper(
  Canvas canvas,
  Size size, {
  required double rotorPhase,
  required bool facingRight,
}) {
  CanyonArtPainter.drawChopper(
    canvas,
    size,
    rotorPhase: rotorPhase,
    facingRight: facingRight,
  );
}

void drawStrikerJet(
  Canvas canvas,
  Size size, {
  required bool facingRight,
}) {
  CanyonArtPainter.drawStrikerJet(
    canvas,
    size,
    facingRight: facingRight,
  );
}

void drawFuelDepot(
  Canvas canvas,
  Size size, {
  required double pulsePhase,
}) {
  CanyonArtPainter.drawFuelDepot(
    canvas,
    size,
    pulsePhase: pulsePhase,
  );
}

void drawBridge(
  Canvas canvas,
  Size size, {
  required double width,
  required int hp,
  required int maxHp,
}) {
  CanyonArtPainter.drawBridge(
    canvas,
    size,
    width: width,
    hp: hp,
    maxHp: maxHp,
  );
}

void drawPlasmaBolt(Canvas canvas, Size size) {
  CanyonArtPainter.drawPlasmaBolt(canvas, size);
}
