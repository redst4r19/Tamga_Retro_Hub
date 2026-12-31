import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';

/// Classic 8-bit/16-bit inspired retro river & stepped pixel-block terrain renderer.
///
/// Always draws strictly inside the fixed **screen-space** `0..360 x 0..640`
/// viewport by converting every canyon slice's `worldY` via `game.worldToScreenY`.
class CanyonTerrainComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame> {
  CanyonTerrainComponent() : super(priority: -10);

  double _waterTime = 0.0;

  // Classic royal-cobalt river palette.
  final Paint _riverDeepPaint = Paint()
    ..color = const Color(0xFF1D4ED8)
    ..isAntiAlias = false;
  final Paint _riverCurrentPaint = Paint()
    ..color = const Color(0xFF2563EB)
    ..isAntiAlias = false;
  final Paint _waveBrightPaint = Paint()
    ..color = const Color.fromRGBO(147, 197, 253, 0.42)
    ..isAntiAlias = false;
  final Paint _waveSoftPaint = Paint()
    ..color = const Color.fromRGBO(191, 219, 254, 0.25)
    ..isAntiAlias = false;
  final Paint _shoreFoamPaint = Paint()
    ..color = const Color.fromRGBO(224, 242, 254, 0.60)
    ..isAntiAlias = false;

  // Stepped emerald retro grass & sandy-ochre cliff shoreline.
  final Paint _shoreYellowPaint = Paint()
    ..color = const Color(0xFFFACC15)
    ..isAntiAlias = false;
  final Paint _shoreOchrePaint = Paint()
    ..color = const Color(0xFFD97706)
    ..isAntiAlias = false;
  final Paint _grassBrightPaint = Paint()
    ..color = const Color(0xFF22C55E)
    ..isAntiAlias = false;
  final Paint _grassMidPaint = Paint()
    ..color = const Color(0xFF16A34A)
    ..isAntiAlias = false;
  final Paint _grassDarkPaint = Paint()
    ..color = const Color(0xFF15803D)
    ..isAntiAlias = false;
  final Paint _grassDeepPaint = Paint()
    ..color = const Color(0xFF166534)
    ..isAntiAlias = false;

  // Retro scenery props (pine trees & small white/red outpost houses).
  final Paint _treeTrunkPaint = Paint()
    ..color = const Color(0xFF78350F)
    ..isAntiAlias = false;
  final Paint _treeDarkPaint = Paint()
    ..color = const Color(0xFF14532D)
    ..isAntiAlias = false;
  final Paint _treeLightPaint = Paint()
    ..color = const Color(0xFF4ADE80)
    ..isAntiAlias = false;
  final Paint _houseWallPaint = Paint()
    ..color = const Color(0xFFF8FAFC)
    ..isAntiAlias = false;
  final Paint _houseRoofPaint = Paint()
    ..color = const Color(0xFFDC2626)
    ..isAntiAlias = false;
  final Paint _houseDoorPaint = Paint()
    ..color = const Color(0xFF1E293B)
    ..isAntiAlias = false;

  // Retro highway bridge approaches.
  final Paint _roadAsphaltPaint = Paint()
    ..color = const Color(0xFF334155)
    ..isAntiAlias = false;
  final Paint _roadEdgePaint = Paint()
    ..color = const Color(0xFF94A3B8)
    ..isAntiAlias = false;
  final Paint _roadDashPaint = Paint()
    ..color = const Color(0xFFFACC15)
    ..isAntiAlias = false;

  // Ultra-subtle CRT horizontal scanlines.
  final Paint _scanlinePaint = Paint()
    ..color = const Color.fromRGBO(0, 0, 0, 0.045)
    ..isAntiAlias = false;

  static double _snap4(double value) => (value / 4.0).round() * 4.0;

  @override
  void update(double dt) {
    super.update(dt);
    if (game.phase == GamePhase.playing) {
      _waterTime += dt;
    }
  }

  @override
  void render(Canvas canvas) {
    // 1. Always paint full fixed viewport in vibrant classic cobalt river blue.
    canvas.drawRect(
      const Rect.fromLTWH(0.0, 0.0, kWorldWidth, kWorldHeight),
      _riverDeepPaint,
    );
    canvas.drawRect(
      const Rect.fromLTWH(kWorldWidth * 0.18, 0.0, kWorldWidth * 0.64, kWorldHeight),
      _riverCurrentPaint,
    );

    // 2. Blocky retro horizontal pixel-wave highlights anchored to world rows.
    final minWorldY = game.cameraTopY - (kSliceHeight * 2.0);
    final maxWorldY = game.cameraTopY + kWorldHeight + (kSliceHeight * 2.0);
    _renderRetroWaves(canvas, minWorldY, maxWorldY);

    // 3. Stepped pixel-block river banks, bridge roads, scenery, and islands.
    final slices = game.generator.slicesInRange(minWorldY, maxWorldY);
    if (slices.isNotEmpty) {
      _renderBankStrips(canvas, slices);
      _renderBridgeApproaches(canvas, slices);
      _renderRetroScenery(canvas, slices);
      _renderIslands(canvas, slices);
    }

    // 4. Ultra-subtle retro CRT scanlines across the fixed viewport.
    for (var y = 0.0; y < kWorldHeight; y += 4.0) {
      canvas.drawRect(
        Rect.fromLTWH(0.0, y, kWorldWidth, 1.0),
        _scanlinePaint,
      );
    }
  }

  void _renderRetroWaves(Canvas canvas, double minWorldY, double maxWorldY) {
    const rowSpacing = 28.0;
    final firstRow = (minWorldY / rowSpacing).floor();
    final lastRow = (maxWorldY / rowSpacing).ceil();

    for (var row = firstRow; row <= lastRow; row++) {
      final worldY = row * rowSpacing;
      final screenY = _snap4(game.worldToScreenY(worldY));
      if (screenY < -8.0 || screenY > kWorldHeight + 8.0) continue;

      final hash1 = ((row * 73856093) ^ 0x5A17) & 0x7FFFFFFF;
      final hash2 = ((row * 19349663) ^ 0x2F91) & 0x7FFFFFFF;
      final phaseShift = ((math.sin(_waterTime * 2.4 + row * 0.9) * 4.0) / 4.0).round() * 4.0;

      final x1 = _snap4(40.0 + (hash1 % 268)) + phaseShift;
      final w1 = 16.0 + ((hash1 % 3) * 4.0);
      canvas.drawRect(Rect.fromLTWH(x1, screenY, w1, 3.0), _waveBrightPaint);

      final x2 = _snap4(32.0 + (hash2 % 280)) - phaseShift;
      final w2 = 12.0 + ((hash2 % 2) * 4.0);
      canvas.drawRect(Rect.fromLTWH(x2, screenY + 12.0, w2, 2.0), _waveSoftPaint);
    }
  }

  void _renderBankStrips(Canvas canvas, List<CanyonSlice> slices) {
    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final topY = game.worldToScreenY(slice.worldY - kSliceHeight);
      final bottomY = game.worldToScreenY(slice.worldY) + 1.0;
      if (bottomY < -8.0 || topY > kWorldHeight + 8.0) continue;

      // Split each 32px slice into two 16px stepped pixel tiers for classic
      // jagged retro river banks.
      final midY = (topY + bottomY) * 0.5;
      final nextSlice = i + 1 < slices.length ? slices[i + 1] : slice;

      final leftLowerX = _snap4(slice.leftWallX);
      final leftUpperX = _snap4((slice.leftWallX + nextSlice.leftWallX) * 0.5);
      final rightLowerX = _snap4(slice.rightWallX);
      final rightUpperX = _snap4((slice.rightWallX + nextSlice.rightWallX) * 0.5);

      final sliceIdx = (-slice.worldY / kSliceHeight).round();
      final bandAlt = sliceIdx.isEven;

      _drawLeftBankBand(canvas, leftLowerX, midY, bottomY, bandAlt);
      _drawLeftBankBand(canvas, leftUpperX, topY, midY + 1.0, !bandAlt);

      _drawRightBankBand(canvas, rightLowerX, midY, bottomY, bandAlt);
      _drawRightBankBand(canvas, rightUpperX, topY, midY + 1.0, !bandAlt);
    }
  }

  void _drawLeftBankBand(
    Canvas canvas,
    double edgeX,
    double topY,
    double bottomY,
    bool alt,
  ) {
    final h = bottomY - topY;
    if (h <= 0 || edgeX <= 0) return;

    // Outer deep forest -> dark grass -> bright grass -> ochre cliff -> yellow rim -> foam.
    canvas.drawRect(
      Rect.fromLTWH(0.0, topY, edgeX, h),
      alt ? _grassBrightPaint : _grassMidPaint,
    );
    if (edgeX > 28.0) {
      canvas.drawRect(
        Rect.fromLTWH(0.0, topY, edgeX - 24.0, h),
        _grassDarkPaint,
      );
    }
    if (edgeX > 52.0) {
      canvas.drawRect(
        Rect.fromLTWH(0.0, topY, edgeX - 48.0, h),
        _grassDeepPaint,
      );
    }
    // Ochre & yellow shoreline step.
    canvas.drawRect(
      Rect.fromLTWH(math.max(0.0, edgeX - 8.0), topY, math.min(8.0, edgeX), h),
      _shoreOchrePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(math.max(0.0, edgeX - 4.0), topY, math.min(4.0, edgeX), h),
      _shoreYellowPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(edgeX, topY, 3.0, h),
      _shoreFoamPaint,
    );
  }

  void _drawRightBankBand(
    Canvas canvas,
    double edgeX,
    double topY,
    double bottomY,
    bool alt,
  ) {
    final h = bottomY - topY;
    final width = kWorldWidth - edgeX;
    if (h <= 0 || width <= 0) return;

    canvas.drawRect(
      Rect.fromLTWH(edgeX, topY, width, h),
      alt ? _grassBrightPaint : _grassMidPaint,
    );
    if (width > 28.0) {
      canvas.drawRect(
        Rect.fromLTWH(edgeX + 24.0, topY, width - 24.0, h),
        _grassDarkPaint,
      );
    }
    if (width > 52.0) {
      canvas.drawRect(
        Rect.fromLTWH(edgeX + 48.0, topY, width - 48.0, h),
        _grassDeepPaint,
      );
    }
    // Ochre & yellow shoreline step.
    canvas.drawRect(
      Rect.fromLTWH(edgeX, topY, math.min(8.0, width), h),
      _shoreOchrePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(edgeX, topY, math.min(4.0, width), h),
      _shoreYellowPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(edgeX - 3.0, topY, 3.0, h),
      _shoreFoamPaint,
    );
  }

  void _renderBridgeApproaches(Canvas canvas, List<CanyonSlice> slices) {
    for (final slice in slices) {
      if (!slice.isBridgeZone) continue;
      final index = (-slice.worldY / kSliceHeight).round();
      if (index > 0 && index % 100 == 0) {
        final centerY = game.worldToScreenY(slice.worldY);
        final roadTop = centerY - 13.0;
        const roadHeight = 26.0;

        // Left highway approach.
        final leftW = _snap4(slice.leftWallX) + 4.0;
        canvas.drawRect(Rect.fromLTWH(0.0, roadTop, leftW, roadHeight), _roadAsphaltPaint);
        canvas.drawRect(Rect.fromLTWH(0.0, roadTop, leftW, 2.0), _roadEdgePaint);
        canvas.drawRect(
          Rect.fromLTWH(0.0, roadTop + roadHeight - 2.0, leftW, 2.0),
          _roadEdgePaint,
        );
        for (var x = 4.0; x < leftW - 10.0; x += 18.0) {
          canvas.drawRect(
            Rect.fromLTWH(x, centerY - 1.5, math.min(10.0, leftW - x - 4.0), 3.0),
            _roadDashPaint,
          );
        }

        // Right highway approach.
        final rightX = _snap4(slice.rightWallX) - 4.0;
        final rightW = kWorldWidth - rightX;
        canvas.drawRect(Rect.fromLTWH(rightX, roadTop, rightW, roadHeight), _roadAsphaltPaint);
        canvas.drawRect(Rect.fromLTWH(rightX, roadTop, rightW, 2.0), _roadEdgePaint);
        canvas.drawRect(
          Rect.fromLTWH(rightX, roadTop + roadHeight - 2.0, rightW, 2.0),
          _roadEdgePaint,
        );
        for (var x = rightX + 6.0; x < kWorldWidth - 6.0; x += 18.0) {
          canvas.drawRect(
            Rect.fromLTWH(x, centerY - 1.5, math.min(10.0, kWorldWidth - x - 2.0), 3.0),
            _roadDashPaint,
          );
        }
      }
    }
  }

  void _renderRetroScenery(Canvas canvas, List<CanyonSlice> slices) {
    for (final slice in slices) {
      if (slice.isBridgeZone) continue;
      final index = (-slice.worldY / kSliceHeight).round();
      if (index <= 0) continue;

      final screenY = game.worldToScreenY(slice.worldY - kSliceHeight * 0.5);
      if (screenY < -24.0 || screenY > kWorldHeight + 24.0) continue;

      final hash = ((index * 2654435761) ^ 0x3D51) & 0x7FFFFFFF;

      // Left bank scenery (trees or tiny retro outpost house).
      final leftSpace = slice.leftWallX - 18.0;
      if (leftSpace > 20.0 && (hash % 3 == 0)) {
        final px = _snap4(12.0 + ((hash >> 3) % (leftSpace.floor() - 10)));
        if (hash % 15 == 0 && leftSpace > 36.0) {
          _drawRetroHouse(canvas, px, screenY);
        } else {
          _drawPixelTree(canvas, px, screenY);
        }
      }

      // Right bank scenery.
      final rightStart = slice.rightWallX + 18.0;
      final rightSpace = kWorldWidth - rightStart - 12.0;
      if (rightSpace > 20.0 && ((hash >> 5) % 3 == 0)) {
        final px = _snap4(rightStart + ((hash >> 9) % (rightSpace.floor() - 8)));
        if ((hash >> 2) % 15 == 0 && rightSpace > 36.0) {
          _drawRetroHouse(canvas, px, screenY);
        } else {
          _drawPixelTree(canvas, px, screenY);
        }
      }
    }
  }

  void _drawPixelTree(Canvas canvas, double cx, double cy) {
    // Trunk.
    canvas.drawRect(Rect.fromLTWH(cx - 2.0, cy + 4.0, 4.0, 6.0), _treeTrunkPaint);
    // Stacked 8-bit pine layers.
    canvas.drawRect(Rect.fromLTWH(cx - 8.0, cy - 2.0, 16.0, 6.0), _treeDarkPaint);
    canvas.drawRect(Rect.fromLTWH(cx - 6.0, cy - 7.0, 12.0, 5.0), _treeDarkPaint);
    canvas.drawRect(Rect.fromLTWH(cx - 3.0, cy - 11.0, 6.0, 4.0), _treeLightPaint);
    canvas.drawRect(Rect.fromLTWH(cx - 6.0, cy - 2.0, 8.0, 3.0), _treeLightPaint);
  }

  void _drawRetroHouse(Canvas canvas, double cx, double cy) {
    // Classic small white house with bright red pitched pixel roof.
    canvas.drawRect(Rect.fromLTWH(cx - 9.0, cy - 2.0, 18.0, 11.0), _houseWallPaint);
    canvas.drawRect(Rect.fromLTWH(cx - 11.0, cy - 5.0, 22.0, 4.0), _houseRoofPaint);
    canvas.drawRect(Rect.fromLTWH(cx - 7.0, cy - 9.0, 14.0, 4.0), _houseRoofPaint);
    canvas.drawRect(Rect.fromLTWH(cx - 2.0, cy + 3.0, 4.0, 6.0), _houseDoorPaint);
  }

  void _renderIslands(Canvas canvas, List<CanyonSlice> slices) {
    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      if (!slice.hasIsland) continue;

      final topY = game.worldToScreenY(slice.worldY - kSliceHeight);
      final bottomY = game.worldToScreenY(slice.worldY) + 1.0;
      if (bottomY < -8.0 || topY > kWorldHeight + 8.0) continue;

      final leftX = _snap4(slice.islandLeftX);
      final rightX = _snap4(slice.islandRightX);
      final w = rightX - leftX;
      if (w < 8.0) continue;

      final h = bottomY - topY;
      // Water foam halo.
      canvas.drawRect(
        Rect.fromLTWH(leftX - 3.0, topY, w + 6.0, h),
        _shoreFoamPaint,
      );
      // Yellow sandy shoreline.
      canvas.drawRect(
        Rect.fromLTWH(leftX, topY, w, h),
        _shoreYellowPaint,
      );
      // Ochre inner rim.
      if (w > 8.0) {
        canvas.drawRect(
          Rect.fromLTWH(leftX + 4.0, topY, w - 8.0, h),
          _shoreOchrePaint,
        );
      }
      // Bright emerald grass interior.
      if (w > 14.0) {
        canvas.drawRect(
          Rect.fromLTWH(leftX + 7.0, topY, w - 14.0, h),
          _grassBrightPaint,
        );
      }
      if (w > 24.0) {
        canvas.drawRect(
          Rect.fromLTWH(leftX + 12.0, topY, w - 24.0, h),
          _grassDarkPaint,
        );
      }

      // Add a tiny retro pine tree in the center of wider islands.
      final idx = (-slice.worldY / kSliceHeight).round();
      if (w >= 32.0 && idx % 3 == 0) {
        _drawPixelTree(canvas, (leftX + rightX) * 0.5, (topY + bottomY) * 0.5);
      }
    }
  }
}
