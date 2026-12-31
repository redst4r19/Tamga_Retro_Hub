import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// GPU-backed pre-rendered sprite cache turning pixel-grid matrices into single
/// `drawImageRect` blits per frame with `FilterQuality.none` crispness.
abstract final class CanyonSpriteCache {
  static final Map<String, ui.Image> _images = <String, ui.Image>{};
  static bool _warming = false;
  static bool _warmed = false;

  static bool get isReady => _warmed && _images.isNotEmpty;

  static ui.Image? get(String key) => _images[key];

  /// Pre-bakes all static retro sprites into GPU textures once at startup.
  /// Safe in headless tests: silently falls back to direct RLE drawing on error.
  static Future<void> warmUp() async {
    if (_warmed || _warming) return;
    _warming = true;
    try {
      await Future.wait(<Future<void>>[
        _bake('player_center', 144, 128, (canvas, size) {
          CanyonArtPainter._drawPlayerBody(canvas, size, bank: 0.0);
        }),
        _bake('player_left', 144, 128, (canvas, size) {
          CanyonArtPainter._drawPlayerBody(canvas, size, bank: -0.7);
        }),
        _bake('player_right', 144, 128, (canvas, size) {
          CanyonArtPainter._drawPlayerBody(canvas, size, bank: 0.7);
        }),
        _bake('boat_r', 138, 66, (canvas, size) {
          CanyonArtPainter._drawBoatBody(canvas, size, facingRight: true);
        }),
        _bake('boat_l', 138, 66, (canvas, size) {
          CanyonArtPainter._drawBoatBody(canvas, size, facingRight: false);
        }),
        _bake('chopper_r_0', 120, 90, (canvas, size) {
          CanyonArtPainter._drawChopperBody(
            canvas,
            size,
            wideRotor: true,
            facingRight: true,
          );
        }),
        _bake('chopper_r_1', 120, 90, (canvas, size) {
          CanyonArtPainter._drawChopperBody(
            canvas,
            size,
            wideRotor: false,
            facingRight: true,
          );
        }),
        _bake('chopper_l_0', 120, 90, (canvas, size) {
          CanyonArtPainter._drawChopperBody(
            canvas,
            size,
            wideRotor: true,
            facingRight: false,
          );
        }),
        _bake('chopper_l_1', 120, 90, (canvas, size) {
          CanyonArtPainter._drawChopperBody(
            canvas,
            size,
            wideRotor: false,
            facingRight: false,
          );
        }),
        _bake('striker_r', 114, 78, (canvas, size) {
          CanyonArtPainter._drawStrikerBody(canvas, size, facingRight: true);
        }),
        _bake('striker_l', 114, 78, (canvas, size) {
          CanyonArtPainter._drawStrikerBody(canvas, size, facingRight: false);
        }),
        _bake('fuel_base', 114, 156, (canvas, size) {
          CanyonArtPainter._drawFuelBody(canvas, size);
        }),
        _bake('speed_pkg', 90, 90, (canvas, size) {
          CanyonArtPainter._drawSpeedPackageBody(canvas, size);
        }),
        _bake('bolt', 18, 54, (canvas, size) {
          CanyonArtPainter._drawBoltBody(canvas, size);
        }),
      ]);
      _warmed = true;
    } catch (_) {
      // Fallback safely to RLE direct drawing when running headless.
    } finally {
      _warming = false;
    }
  }

  static Future<void> _bake(
    String key,
    int width,
    int height,
    void Function(Canvas canvas, Size size) painter,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    painter(canvas, Size(width.toDouble(), height.toDouble()));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    _images[key]?.dispose();
    _images[key] = image;
  }
}

/// Authentic 8-bit/16-bit retro pixel-grid sprite renderers for Canyon Wing.
///
/// Uses GPU-cached [ui.Image] blits when [CanyonSpriteCache] is warm, falling
/// back seamlessly to horizontal run-length-merged pixel-grid rectangles.
abstract final class CanyonArtPainter {
  static final Paint _blitPaint = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;

  static final Paint _gridPaint = Paint()..isAntiAlias = false;

  static void _blitImage(Canvas canvas, ui.Image image, Rect dst) {
    final src = Rect.fromLTWH(
      0.0,
      0.0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(image, src, dst, _blitPaint);
  }

  /// Renders an ASCII pixel-art matrix using horizontal run-length merging so
  /// adjacent cells of the same color emit a single `drawRect` call.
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

    for (var r = 0; r < rowCount; r++) {
      final line = rows[r];
      final y = r * cellH;
      var c = 0;
      while (c < colCount) {
        final key = line[mirrorX ? (colCount - 1 - c) : c];
        if (key == '.' || key == ' ') {
          c++;
          continue;
        }
        final color = palette[key];
        if (color == null) {
          c++;
          continue;
        }
        var runEnd = c + 1;
        while (runEnd < colCount &&
            line[mirrorX ? (colCount - 1 - runEnd) : runEnd] == key) {
          runEnd++;
        }
        _gridPaint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(
            c * cellW,
            y,
            ((runEnd - c) * cellW) + 0.35,
            cellH + 0.35,
          ),
          _gridPaint,
        );
        c = runEnd;
      }
    }
  }

  static const List<String> _playerRows = <String>[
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

  static const Map<String, Color> _playerPalette = <String, Color>{
    'O': Color(0xFF0F172A),
    'W': Color(0xFFF8FAFC),
    'G': Color(0xFFCBD5E1),
    'R': Color(0xFFEF4444),
    'C': Color(0xFF0EA5E9),
  };

  static void _drawPlayerBody(
    Canvas canvas,
    Size size, {
    required double bank,
  }) {
    final w = size.width;
    final h = size.height;
    final clampedBank = bank.clamp(-1.0, 1.0).toDouble();
    final shiftX = clampedBank * (w * 0.05);
    final bankScaleX = 1.0 - (clampedBank.abs() * 0.14);

    canvas.save();
    canvas.translate((w * 0.5) + shiftX, h * 0.5);
    canvas.scale(bankScaleX, 1.0);
    canvas.translate(-w * 0.5, -h * 0.5);
    _drawPixelGrid(
      canvas,
      size,
      _playerRows,
      _playerPalette,
      mirrorX: clampedBank > 0.25,
    );
    canvas.restore();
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
      _gridPaint
        ..color = const Color.fromRGBO(56, 189, 248, 0.20)
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(w * 0.06, h * 0.04, w * 0.88, h * 0.90),
        _gridPaint,
      );
      _gridPaint
        ..color = const Color.fromRGBO(186, 230, 253, 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawRect(
        Rect.fromLTWH(w * 0.06, h * 0.04, w * 0.88, h * 0.90),
        _gridPaint,
      );
      _gridPaint.style = PaintingStyle.fill;

      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = const Color.fromRGBO(255, 255, 255, 0.50),
      );
    }

    final bodyRect = Rect.fromLTWH(0.0, 0.0, w, h * 0.85);
    final cacheKey = clampedBank < -0.25
        ? 'player_left'
        : (clampedBank > 0.25 ? 'player_right' : 'player_center');
    final cached = CanyonSpriteCache.get(cacheKey);
    if (cached != null) {
      _blitImage(canvas, cached, bodyRect);
    } else {
      _drawPlayerBody(canvas, Size(w, h * 0.85), bank: clampedBank);
    }

    // Flickering yellow / orange / red pixel thruster blocks.
    final flicker = (thrusterPhase * 1.4).floor().isEven;
    final cellW = w / 15.0;
    final flameTop = h * 0.82;
    final leftNozzleX = w * (5.0 / 15.0);
    final rightNozzleX = w * (9.0 / 15.0);
    final centerNozzleX = w * (7.0 / 15.0);
    final tipHeight = flicker ? h * 0.17 : h * 0.12;

    _gridPaint.color = const Color(0xFFEF4444);
    canvas.drawRect(
      Rect.fromLTWH(leftNozzleX, flameTop, cellW * 1.2, tipHeight * 0.72),
      _gridPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(rightNozzleX, flameTop, cellW * 1.2, tipHeight * 0.72),
      _gridPaint,
    );
    _gridPaint.color = const Color(0xFFF97316);
    canvas.drawRect(
      Rect.fromLTWH(centerNozzleX - cellW * 0.4, flameTop, cellW * 1.8, tipHeight),
      _gridPaint,
    );
    _gridPaint.color = const Color(0xFFFEF08A);
    canvas.drawRect(
      Rect.fromLTWH(centerNozzleX, flameTop, cellW * 1.0, tipHeight * 0.58),
      _gridPaint,
    );

    if (invincibleBlink) {
      canvas.restore();
    }
    canvas.restore();
  }

  static const List<String> _boatRows = <String>[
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

  static const Map<String, Color> _boatPalette = <String, Color>{
    'O': Color(0xFF0F172A),
    'N': Color(0xFF1E3A8A),
    'R': Color(0xFFDC2626),
    'W': Color(0xFFFDE68A),
    'C': Color(0xFF38BDF8),
    'Y': Color(0xFFFACC15),
  };

  static void _drawBoatBody(
    Canvas canvas,
    Size size, {
    required bool facingRight,
  }) {
    _drawPixelGrid(
      canvas,
      size,
      _boatRows,
      _boatPalette,
      mirrorX: !facingRight,
    );
  }

  /// Classic blocky navy/red/cream river gunboat with white pixel wake blocks.
  static void drawPatrolBoat(
    Canvas canvas,
    Size size, {
    required double wakePhase,
    required bool facingRight,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final cached = CanyonSpriteCache.get(facingRight ? 'boat_r' : 'boat_l');
    if (cached != null) {
      _blitImage(canvas, cached, Offset.zero & size);
    } else {
      _drawBoatBody(canvas, size, facingRight: facingRight);
    }

    _gridPaint.color = const Color.fromRGBO(248, 250, 252, 0.85);
    final flip = (wakePhase * 1.5).floor().isEven;
    final wakeX = facingRight ? 0.0 : w * 0.86;
    canvas.drawRect(
      Rect.fromLTWH(wakeX, flip ? h * 0.56 : h * 0.66, w * 0.12, h * 0.16),
      _gridPaint,
    );
  }

  static const Map<String, Color> _chopperPalette = <String, Color>{
    'O': Color(0xFF0F172A),
    'Y': Color(0xFFFACC15),
    'T': Color(0xFF0D9488),
    'D': Color(0xFF1E3A8A),
    'C': Color(0xFF38BDF8),
    'W': Color(0xFFF8FAFC),
  };

  static void _drawChopperBody(
    Canvas canvas,
    Size size, {
    required bool wideRotor,
    required bool facingRight,
  }) {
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
    _drawPixelGrid(
      canvas,
      size,
      rows,
      _chopperPalette,
      mirrorX: !facingRight,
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
    final key =
        'chopper_${facingRight ? 'r' : 'l'}_${wideRotor ? '0' : '1'}';
    final cached = CanyonSpriteCache.get(key);
    if (cached != null) {
      _blitImage(canvas, cached, Offset.zero & size);
    } else {
      _drawChopperBody(
        canvas,
        size,
        wideRotor: wideRotor,
        facingRight: facingRight,
      );
    }
  }

  static const List<String> _strikerRows = <String>[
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

  static const Map<String, Color> _strikerPalette = <String, Color>{
    'O': Color(0xFF0F172A),
    'R': Color(0xFFEF4444),
    'S': Color(0xFFE2E8F0),
    'C': Color(0xFFFACC15),
    'Y': Color(0xFFFB923C),
  };

  static void _drawStrikerBody(
    Canvas canvas,
    Size size, {
    required bool facingRight,
  }) {
    _drawPixelGrid(
      canvas,
      size,
      _strikerRows,
      _strikerPalette,
      mirrorX: !facingRight,
    );
  }

  /// Sleek blocky crimson/silver retro interceptor jet crossing the canyon.
  static void drawStrikerJet(
    Canvas canvas,
    Size size, {
    required bool facingRight,
  }) {
    if (size.width <= 0 || size.height <= 0) return;
    final cached = CanyonSpriteCache.get(facingRight ? 'striker_r' : 'striker_l');
    if (cached != null) {
      _blitImage(canvas, cached, Offset.zero & size);
    } else {
      _drawStrikerBody(canvas, size, facingRight: facingRight);
    }
  }

  static void _drawFuelBody(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    _gridPaint.color = const Color(0xFF0F172A);
    canvas.drawRect(Offset.zero & size, _gridPaint);

    final inner = Rect.fromLTWH(w * 0.065, h * 0.048, w * 0.87, h * 0.904);
    const stripeCount = 8;
    final stripeH = inner.height / stripeCount;

    for (var i = 0; i < stripeCount; i++) {
      _gridPaint.color = i.isEven
          ? const Color(0xFFDC2626)
          : const Color(0xFFF8FAFC);
      canvas.drawRect(
        Rect.fromLTWH(
          inner.left,
          inner.top + (i * stripeH),
          inner.width,
          stripeH + 0.4,
        ),
        _gridPaint,
      );
    }

    final placardW = w * 0.50;
    final placardX = (w - placardW) * 0.5;
    _gridPaint.color = const Color(0xFF0F172A);
    canvas.drawRect(
      Rect.fromLTWH(placardX, h * 0.06, placardW, h * 0.88),
      _gridPaint,
    );

    const letters = <String>[
      'XXX', 'X..', 'XX.', 'X..', '...',
      'X.X', 'X.X', 'X.X', 'XXX', '...',
      'XXX', 'X..', 'XX.', 'XXX', '...',
      'X..', 'X..', 'X..', 'XXX',
    ];

    final padX = w * 0.08;
    final padY = h * 0.11;
    final letterBox = Rect.fromLTWH(
      placardX + padX,
      padY,
      placardW - (padX * 2.0),
      h - (padY * 2.0),
    );
    final lw = letterBox.width / 3.0;
    final lh = letterBox.height / letters.length;
    _gridPaint.color = const Color(0xFFFACC15);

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
            _gridPaint,
          );
        }
      }
    }
  }

  /// Iconic bold red & white alternating horizontal-stripe fuel barge with
  /// crisp stacked pixel letters **`F` `U` `E` `L`**.
  static void drawFuelDepot(
    Canvas canvas,
    Size size, {
    required double pulsePhase,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final pulse = 0.5 + 0.5 * math.sin(pulsePhase);

    if (pulse > 0.35) {
      _gridPaint.color = Color.fromARGB(
        (70 + (110 * pulse)).round().clamp(0, 255),
        250,
        204,
        21,
      );
      canvas.drawRect(Rect.fromLTWH(-2.0, -2.0, w + 4.0, h + 4.0), _gridPaint);
    }

    final cached = CanyonSpriteCache.get('fuel_base');
    if (cached != null) {
      _blitImage(canvas, cached, Offset.zero & size);
    } else {
      _drawFuelBody(canvas, size);
    }

    _gridPaint.color = pulse > 0.5
        ? const Color(0xFFFEF08A)
        : const Color(0xFFF59E0B);
    const cs = 4.0;
    canvas.drawRect(const Rect.fromLTWH(0.0, 0.0, cs, cs), _gridPaint);
    canvas.drawRect(Rect.fromLTWH(w - cs, 0.0, cs, cs), _gridPaint);
    canvas.drawRect(Rect.fromLTWH(0.0, h - cs, cs, cs), _gridPaint);
    canvas.drawRect(Rect.fromLTWH(w - cs, h - cs, cs, cs), _gridPaint);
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

    _gridPaint.color = const Color.fromRGBO(15, 23, 42, 0.55);
    canvas.drawRect(Rect.fromLTWH(left, h * 0.16, spanWidth, h * 0.84), _gridPaint);

    _gridPaint.color = const Color(0xFF1F2937);
    canvas.drawRect(Rect.fromLTWH(left, 0.0, spanWidth, h * 0.90), _gridPaint);

    final railH = math.max(5.0, h * 0.18);
    _gridPaint.color = const Color(0xFFD97706);
    canvas.drawRect(Rect.fromLTWH(left, 0.0, spanWidth, railH), _gridPaint);
    canvas.drawRect(Rect.fromLTWH(left, h * 0.90 - railH, spanWidth, railH), _gridPaint);

    _gridPaint.color = const Color(0xFFFACC15);
    canvas.drawRect(Rect.fromLTWH(left, 0.0, spanWidth, 2.5), _gridPaint);
    canvas.drawRect(Rect.fromLTWH(left, h * 0.90 - railH, spanWidth, 2.0), _gridPaint);

    final dashY = h * 0.45 - 2.0;
    var dx = left + 10.0;
    var dashIdx = 0;
    while (dx < right - 14.0) {
      _gridPaint.color = dashIdx.isEven
          ? const Color(0xFFFACC15)
          : const Color(0xFFF8FAFC);
      canvas.drawRect(
        Rect.fromLTWH(dx, dashY, math.min(12.0, right - dx - 8.0), 4.0),
        _gridPaint,
      );
      dx += 18.0;
      dashIdx++;
    }

    _gridPaint.color = const Color(0xFF9CA3AF);
    final bayCount = math.max(4, (spanWidth / 24.0).round());
    final bayW = spanWidth / bayCount;
    for (var i = 0; i <= bayCount; i++) {
      final bx = left + (i * bayW) - 2.0;
      canvas.drawRect(Rect.fromLTWH(bx, 0.0, 4.0, railH + 2.0), _gridPaint);
      canvas.drawRect(
        Rect.fromLTWH(bx, h * 0.90 - railH - 2.0, 4.0, railH + 2.0),
        _gridPaint,
      );
    }

    final cx = left + (spanWidth * 0.5);
    _gridPaint.color = isDamaged
        ? const Color(0xFFEF4444)
        : const Color(0xFFFACC15);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, h * 0.45), width: 18.0, height: 14.0),
      _gridPaint,
    );
    _gridPaint.color = const Color(0xFF0F172A);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, h * 0.45), width: 10.0, height: 6.0),
      _gridPaint,
    );

    if (isDamaged) {
      _gridPaint.color = const Color(0xFFF97316);
      canvas.drawRect(Rect.fromLTWH(cx - 22.0, h * 0.25, 6.0, 6.0), _gridPaint);
      canvas.drawRect(Rect.fromLTWH(cx - 16.0, h * 0.45, 5.0, 5.0), _gridPaint);
      canvas.drawRect(Rect.fromLTWH(cx + 14.0, h * 0.30, 6.0, 6.0), _gridPaint);
      canvas.drawRect(Rect.fromLTWH(cx + 20.0, h * 0.55, 5.0, 5.0), _gridPaint);
    }
  }

  static const List<String> _speedPkgRows = <String>[
    'OOOOOOOOOOOO',
    'OCCCCCCCCCCO',
    'OCDDDDDDDDCO',
    'OCDY.DY..DCO',
    'OCDYYDYY.DCO',
    'OCD.YY.YYDCO',
    'OCDYYDYY.DCO',
    'OCDY.DY..DCO',
    'OCDDDDDDDDCO',
    'OCGGGGGGGGCO',
    'OCCCCCCCCCCO',
    'OOOOOOOOOOOO',
  ];

  static const Map<String, Color> _speedPkgPalette = <String, Color>{
    'O': Color(0xFF09101E),
    'C': Color(0xFF22D3EE), // neon cyan crate frame
    'D': Color(0xFF0F172A), // dark inner panel
    'Y': Color(0xFFFACC15), // bright gold >> speed chevrons
    'G': Color(0xFF0EA5E9), // cyan bevel highlight
  };

  static void _drawSpeedPackageBody(Canvas canvas, Size size) {
    _drawPixelGrid(canvas, size, _speedPkgRows, _speedPkgPalette);
  }

  /// Rare retro cyan/gold speed & agility boost package crate with pulsing aura.
  static void drawSpeedPackage(
    Canvas canvas,
    Size size, {
    required double pulsePhase,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final pulse = 0.5 + 0.5 * math.sin(pulsePhase);
    if (pulse > 0.25) {
      _gridPaint.color = Color.fromARGB(
        (60 + (115 * pulse)).round().clamp(0, 255),
        34,
        211,
        238,
      );
      canvas.drawRect(Rect.fromLTWH(-3.0, -3.0, w + 6.0, h + 6.0), _gridPaint);
    }

    final cached = CanyonSpriteCache.get('speed_pkg');
    if (cached != null) {
      _blitImage(canvas, cached, Offset.zero & size);
    } else {
      _drawSpeedPackageBody(canvas, size);
    }
  }

  static void _drawBoltBody(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    _gridPaint.color = const Color(0xFFFACC15);
    canvas.drawRect(Rect.fromLTWH(w * 0.15, h * 0.05, w * 0.70, h * 0.72), _gridPaint);
    _gridPaint.color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(w * 0.30, 0.0, w * 0.40, h * 0.50), _gridPaint);
    _gridPaint.color = const Color(0xFFF97316);
    canvas.drawRect(Rect.fromLTWH(w * 0.22, h * 0.76, w * 0.56, h * 0.24), _gridPaint);
  }

  /// Crisp retro bright yellow-white laser bolt with orange tail pixel.
  static void drawSpeedPackage(
  Canvas canvas,
  Size size, {
  required double pulsePhase,
}) {
  CanyonArtPainter.drawSpeedPackage(
    canvas,
    size,
    pulsePhase: pulsePhase,
  );
}

void drawPlasmaBolt(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final cached = CanyonSpriteCache.get('bolt');
    if (cached != null) {
      _blitImage(canvas, cached, Offset.zero & size);
    } else {
      _drawBoltBody(canvas, size);
    }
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

void drawSpeedPackage(
  Canvas canvas,
  Size size, {
  required double pulsePhase,
}) {
  CanyonArtPainter.drawSpeedPackage(
    canvas,
    size,
    pulsePhase: pulsePhase,
  );
}

void drawPlasmaBolt(Canvas canvas, Size size) {
  CanyonArtPainter.drawPlasmaBolt(canvas, size);
}
