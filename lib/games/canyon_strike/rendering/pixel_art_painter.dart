import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Authentic 8-bit/16-bit retro pixel-grid sprite renderers for Canyon Wing.
///
/// All methods render proportionally inside `Offset.zero & size` using crisp
/// un-antialiased pixel grids (`isAntiAlias = false`) with zero external assets.
abstract final class CanyonArtPainter {
  /// Renders an ASCII pixel-art matrix onto `canvas` inside `Offset.zero & size`.
  static void _drawPixelGrid(
    Canvas canvas,
    Size size,
    List<String> rows,
    Map<String, Color> palette, {
    bool mirrorX = false,
  }) {
    final rowCount = rows.length;
    if (rowCount == 0) return;
    final colCount = rows.first.length;
    if (colCount == 0) return;

    final cellW = size.width / colCount;
    final cellH = size.height / rowCount;
    final paint = Paint()..isAntiAlias = false;

    for (var r = 0; r < rowCount; r++) {
      final line = rows[r];
      final y = r * cellH;
      for (var c = 0; c < colCount; c++) {
        final key = line[mirrorX ? (colCount - 1 - c) : c];
        if (key == '.' || key == ' ') continue;
        final color = palette[key];
        if (color == null) continue;
        paint.color = color;
        // Slight overlap (0.35px) prevents hairline gaps between scaled cells.
        canvas.drawRect(
          Rect.fromLTWH(c * cellW, y, cellW + 0.35, cellH + 0.35),
          paint,
        );
      }
    }
  }

  /// Classic white/light-gray delta fighter with bold red wing stripes, dark
  /// cockpit canopy, crisp black pixel outline, bank shift, and flickering
  /// yellow-orange-red pixel thruster blocks.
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

    canvas.save();
    if (invincibleBlink) {
      // Translucent retro shield aura + blink fade.
      canvas.drawRect(
        Rect.fromLTWH(w * 0.06, h * 0.04, w * 0.88, h * 0.90),
        Paint()
          ..color = const Color.fromRGBO(56, 189, 248, 0.20)
          ..isAntiAlias = false,
      );
      canvas.drawRect(
        Rect.fromLTWH(w * 0.06, h * 0.04, w * 0.88, h * 0.90),
        Paint()
          ..color = const Color.fromRGBO(186, 230, 253, 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..isAntiAlias = false,
      );
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = const Color.fromRGBO(255, 255, 255, 0.50),
      );
    }

    // Subtle crisp roll offset when steering left or right.
    final shiftX = clampedBank * (w * 0.05);
    final bankScaleX = 1.0 - (clampedBank.abs() * 0.14);
    canvas.translate((w * 0.5) + shiftX, h * 0.5);
    canvas.scale(bankScaleX, 1.0);
    canvas.translate(-w * 0.5, -h * 0.5);

    const rows = <String>[
      '.......O.......',
      '......OWO......',
      '......OWO......',
      '.....OWCWO.....',
      '.....OWCWO.....',
      '.....OWGWO.....',
      '....OWWWGWO....',
      '...OOWRWRWOO...',
      '..OWWWRWRWWWO..',
      '.OWWWWRWRWWWWO.',
      'OWWWWRRWRRWWWWO',
      'OWWWWRRWRRWWWWO',
      'OWG..OOWOO..GWO',
      '.O...OWWWO...O.',
      '.....ORWRO.....',
      '....OOWWWOO....',
      '....O.OOO.O....',
    ];

    const palette = <String, Color>{
      'O': Color(0xFF0F172A), // crisp dark pixel outline
      'W': Color(0xFFF8FAFC), // classic retro white hull
      'G': Color(0xFFCBD5E1), // light gray shading
      'R': Color(0xFFEF4444), // bold arcade red wing stripes
      'C': Color(0xFF0EA5E9), // cockpit glass
    };

    // Draw jet body inside top 84% of bounds, leaving bottom for pixel flame.
    final bodySize = Size(w, h * 0.85);
    _drawPixelGrid(
      canvas,
      bodySize,
      rows,
      palette,
      mirrorX: clampedBank > 0.25,
    );

    // Classic flickering yellow / orange / red pixel thruster blocks.
    final flicker = (thrusterPhase * 1.4).floor().isEven;
    final flamePaint = Paint()..isAntiAlias = false;
    final cellW = w / 15.0;
    final flameTop = h * 0.82;
    final leftNozzleX = w * (5.0 / 15.0);
    final rightNozzleX = w * (9.0 / 15.0);
    final centerNozzleX = w * (7.0 / 15.0);

    final tipHeight = flicker ? h * 0.17 : h * 0.12;
    // Outer twin red/orange blocks.
    flamePaint.color = const Color(0xFFEF4444);
    canvas.drawRect(
      Rect.fromLTWH(leftNozzleX, flameTop, cellW * 1.2, tipHeight * 0.72),
      flamePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(rightNozzleX, flameTop, cellW * 1.2, tipHeight * 0.72),
      flamePaint,
    );
    // Center bright yellow/orange exhaust jet.
    flamePaint.color = const Color(0xFFF97316);
    canvas.drawRect(
      Rect.fromLTWH(centerNozzleX - cellW * 0.4, flameTop, cellW * 1.8, tipHeight),
      flamePaint,
    );
    flamePaint.color = const Color(0xFFFEF08A);
    canvas.drawRect(
      Rect.fromLTWH(centerNozzleX, flameTop, cellW * 1.0, tipHeight * 0.58),
      flamePaint,
    );

    if (invincibleBlink) {
      canvas.restore();
    }
    canvas.restore();
  }

  /// Classic blocky navy/red/cream river gunboat with turret, funnel, and white
  /// pixel wake blocks.
  static void drawPatrolBoat(
    Canvas canvas,
    Size size, {
    required double wakePhase,
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    const rows = <String>[
      '.......OO.......',
      '......OYYO......',
      '.....OCCCCO.....',
      '.....OWWWWO..O..',
      '..OOOOOOWWOOOOO.',
      '.ONNNNRRRRRRWWNO',
      'ONNNNNRRRRRRWWWO',
      '.ONNNNNNNNNNNNO.',
      '..OOOOOOOOOOOO..',
    ];

    const palette = <String, Color>{
      'O': Color(0xFF0F172A),
      'N': Color(0xFF1E3A8A), // retro navy hull
      'R': Color(0xFFDC2626), // red deck stripe
      'W': Color(0xFFFDE68A), // cream turret / cabin
      'C': Color(0xFF38BDF8), // bridge window
      'Y': Color(0xFFFACC15), // radar mast tip
    };

    _drawPixelGrid(
      canvas,
      size,
      rows,
      palette,
      mirrorX: !facingRight,
    );

    // Classic blocky white pixel wake behind stern.
    final wakePaint = Paint()
      ..color = const Color.fromRGBO(248, 250, 252, 0.85)
      ..isAntiAlias = false;
    final flip = (wakePhase * 1.5).floor().isEven;
    final wakeX = facingRight ? 0.0 : w * 0.86;
    canvas.drawRect(
      Rect.fromLTWH(wakeX, flip ? h * 0.56 : h * 0.66, w * 0.12, h * 0.16),
      wakePaint,
    );
  }

  /// Chunky retro yellow/teal/dark-blue helicopter with 2-frame alternating
  /// pixel rotor blades and landing skids.
  static void drawChopper(
    Canvas canvas,
    Size size, {
    required double rotorPhase,
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final wideRotor = (rotorPhase * 0.8).floor().isEven;
    final rows = <String>[
      wideRotor ? '..WWWWWWWWWWWW..' : '......WWWW......',
      '.......OO.......',
      '.O.....OYYO.....',
      'OWO...OYTTYO....',
      'OYYYYYYYYTCCYO..',
      '.OYYYYYYYTCCYYO.',
      '......OODDDDOO..',
      '.......O....O...',
      '......OOOOOOOO..',
    ];

    const palette = <String, Color>{
      'O': Color(0xFF0F172A),
      'Y': Color(0xFFFACC15), // classic arcade yellow body
      'T': Color(0xFF0D9488), // teal trim
      'D': Color(0xFF1E3A8A), // dark-blue belly
      'C': Color(0xFF38BDF8), // cyan glass cockpit
      'W': Color(0xFFF8FAFC), // spinning white pixel rotor
    };

    _drawPixelGrid(
      canvas,
      size,
      rows,
      palette,
      mirrorX: !facingRight,
    );
  }

  /// Sleek blocky crimson/silver retro interceptor jet crossing the canyon.
  static void drawStrikerJet(
    Canvas canvas,
    Size size, {
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    const rows = <String>[
      '..OO............',
      '..ORO...........',
      '..ORRO..........',
      'Y.ORSSOOOOOO....',
      'OORRRSSSSCCROO..',
      'Y.ORSSOOOOOO....',
      '..ORRO..........',
      '..ORO...........',
      '..OO............',
    ];

    const palette = <String, Color>{
      'O': Color(0xFF0F172A),
      'R': Color(0xFFEF4444), // crimson body
      'S': Color(0xFFE2E8F0), // silver wing flash
      'C': Color(0xFFFACC15), // yellow visor canopy
      'Y': Color(0xFFFB923C), // orange exhaust spark
    };

    _drawPixelGrid(
      canvas,
      size,
      rows,
      palette,
      mirrorX: !facingRight,
    );
  }

  /// Iconic bold red & white alternating horizontal-stripe fuel barge with
  /// crisp stacked pixel letters **`F` `U` `E` `L`** (100% font-independent!).
  static void drawFuelDepot(
    Canvas canvas,
    Size size, {
    required double pulsePhase,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final pulse = 0.5 + 0.5 * math.sin(pulsePhase);
    final beaconPaint = Paint()..isAntiAlias = false;

    // Outer subtle gold pulse border.
    if (pulse > 0.35) {
      beaconPaint.color = Color.fromARGB(
        (70 + (110 * pulse)).round().clamp(0, 255),
        250,
        204,
        21,
      );
      canvas.drawRect(
        Rect.fromLTWH(-2.0, -2.0, w + 4.0, h + 4.0),
        beaconPaint,
      );
    }

    // 1. Dark steel hull border & alternating bold RED / WHITE stripes.
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF0F172A)..isAntiAlias = false);

    final inner = Rect.fromLTWH(2.5, 2.5, w - 5.0, h - 5.0);
    const stripeCount = 8;
    final stripeH = inner.height / stripeCount;
    final stripePaint = Paint()..isAntiAlias = false;

    for (var i = 0; i < stripeCount; i++) {
      stripePaint.color = i.isEven
          ? const Color(0xFFDC2626) // iconic arcade red
          : const Color(0xFFF8FAFC); // crisp white
      canvas.drawRect(
        Rect.fromLTWH(
          inner.left,
          inner.top + (i * stripeH),
          inner.width,
          stripeH + 0.4,
        ),
        stripePaint,
      );
    }

    // 2. Dark central placard column so stacked F-U-E-L letters pop unmistakably.
    final placardW = w * 0.50;
    final placardX = (w - placardW) * 0.5;
    canvas.drawRect(
      Rect.fromLTWH(placardX, 3.0, placardW, h - 6.0),
      Paint()
        ..color = const Color(0xFF0F172A)
        ..isAntiAlias = false,
    );

    // 3. Stacked pixel letters F / U / E / L (5x3 bitmap each).
    const letters = <String>[
      // F
      'XXX',
      'X..',
      'XX.',
      'X..',
      '...',
      // U
      'X.X',
      'X.X',
      'X.X',
      'XXX',
      '...',
      // E
      'XXX',
      'X..',
      'XX.',
      'XXX',
      '...',
      // L
      'X..',
      'X..',
      'X..',
      'XXX',
    ];

    final letterBox = Rect.fromLTWH(
      placardX + 3.0,
      5.5,
      placardW - 6.0,
      h - 11.0,
    );
    final lw = letterBox.width / 3.0;
    final lh = letterBox.height / letters.length;
    final glyphPaint = Paint()
      ..color = const Color(0xFFFACC15)
      ..isAntiAlias = false;

    for (var r = 0; r < letters.length; r++) {
      final line = letters[r];
      for (var c = 0; c < 3; c++) {
        if (line[c] == 'X') {
          canvas.drawRect(
            Rect.fromLTWH(
              letterBox.left + (c * lw),
              letterBox.top + (r * lh),
              lw + 0.35,
              lh + 0.35,
            ),
            glyphPaint,
          );
        }
      }
    }

    // 4. Pulsing gold corner beacon pixels.
    final cornerColor = pulse > 0.5
        ? const Color(0xFFFEF08A)
        : const Color(0xFFF59E0B);
    final cornerPaint = Paint()
      ..color = cornerColor
      ..isAntiAlias = false;
    const cs = 4.0;
    canvas.drawRect(const Rect.fromLTWH(0.0, 0.0, cs, cs), cornerPaint);
    canvas.drawRect(Rect.fromLTWH(w - cs, 0.0, cs, cs), cornerPaint);
    canvas.drawRect(Rect.fromLTWH(0.0, h - cs, cs, cs), cornerPaint);
    canvas.drawRect(Rect.fromLTWH(w - cs, h - cs, cs, cs), cornerPaint);
  }

  /// Classic retro yellow-ochre / charcoal steel truss road bridge with white
  /// & yellow dashed lane markings and flashing red/orange pixel damage cracks.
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
    final isDamaged = clampedHp < safeMax;

    final paint = Paint()..isAntiAlias = false;

    // 1. River drop shadow.
    paint.color = const Color.fromRGBO(15, 23, 42, 0.55);
    canvas.drawRect(Rect.fromLTWH(left, h * 0.16, spanWidth, h * 0.84), paint);

    // 2. Outer charcoal steel deck.
    paint.color = const Color(0xFF1F2937);
    canvas.drawRect(Rect.fromLTWH(left, 0.0, spanWidth, h * 0.90), paint);

    // 3. Classic yellow-ochre truss rails top & bottom.
    final railH = math.max(5.0, h * 0.18);
    paint.color = const Color(0xFFD97706);
    canvas.drawRect(Rect.fromLTWH(left, 0.0, spanWidth, railH), paint);
    canvas.drawRect(Rect.fromLTWH(left, h * 0.90 - railH, spanWidth, railH), paint);

    paint.color = const Color(0xFFFACC15);
    canvas.drawRect(Rect.fromLTWH(left, 0.0, spanWidth, 2.5), paint);
    canvas.drawRect(Rect.fromLTWH(left, h * 0.90 - railH, spanWidth, 2.0), paint);

    // 4. Alternating white/yellow dashed lane stripes across roadway.
    final dashY = h * 0.45 - 2.0;
    var dx = left + 10.0;
    var dashIdx = 0;
    while (dx < right - 14.0) {
      paint.color = dashIdx.isEven
          ? const Color(0xFFFACC15)
          : const Color(0xFFF8FAFC);
      canvas.drawRect(
        Rect.fromLTWH(dx, dashY, math.min(12.0, right - dx - 8.0), 4.0),
        paint,
      );
      dx += 18.0;
      dashIdx++;
    }

    // 5. Blocky steel cross-posts.
    paint.color = const Color(0xFF9CA3AF);
    final bayCount = math.max(4, (spanWidth / 24.0).round());
    final bayW = spanWidth / bayCount;
    for (var i = 0; i <= bayCount; i++) {
      final bx = left + (i * bayW) - 2.0;
      canvas.drawRect(Rect.fromLTWH(bx, 0.0, 4.0, railH + 2.0), paint);
      canvas.drawRect(
        Rect.fromLTWH(bx, h * 0.90 - railH - 2.0, 4.0, railH + 2.0),
        paint,
      );
    }

    // 6. Central weak-point core & flashing red/orange pixel damage cracks.
    final cx = left + (spanWidth * 0.5);
    paint.color = isDamaged
        ? const Color(0xFFEF4444)
        : const Color(0xFFFACC15);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, h * 0.45), width: 18.0, height: 14.0),
      paint,
    );
    paint.color = const Color(0xFF0F172A);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, h * 0.45), width: 10.0, height: 6.0),
      paint,
    );

    if (isDamaged) {
      paint.color = const Color(0xFFF97316);
      canvas.drawRect(Rect.fromLTWH(cx - 22.0, h * 0.25, 6.0, 6.0), paint);
      canvas.drawRect(Rect.fromLTWH(cx - 16.0, h * 0.45, 5.0, 5.0), paint);
      canvas.drawRect(Rect.fromLTWH(cx + 14.0, h * 0.30, 6.0, 6.0), paint);
      canvas.drawRect(Rect.fromLTWH(cx + 20.0, h * 0.55, 5.0, 5.0), paint);
    }
  }

  /// Crisp retro bright yellow-white laser bolt with orange tail pixel.
  static void drawPlasmaBolt(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final paint = Paint()..isAntiAlias = false;

    // Bright yellow body.
    paint.color = const Color(0xFFFACC15);
    canvas.drawRect(Rect.fromLTWH(w * 0.15, h * 0.05, w * 0.70, h * 0.72), paint);

    // Pure white-hot core.
    paint.color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(w * 0.30, 0.0, w * 0.40, h * 0.50), paint);

    // Orange retro tail pixel.
    paint.color = const Color(0xFFF97316);
    canvas.drawRect(Rect.fromLTWH(w * 0.22, h * 0.76, w * 0.56, h * 0.24), paint);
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
