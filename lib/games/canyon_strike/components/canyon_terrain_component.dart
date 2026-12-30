import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';

/// High-performance procedural river & terraced retro canyon cliff renderer.
///
/// Renders only visible slices inside the current camera window using reusable
/// [Paint] instances so frame times stay locked at 60 FPS.
class CanyonTerrainComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame> {
  CanyonTerrainComponent() : super(priority: -10);

  double _waterTime = 0.0;

  // River & shimmer paints.
  final Paint _riverDeepPaint = Paint()..color = const Color(0xFF0A2540);
  final Paint _riverCurrentPaint = Paint()
    ..color = const Color.fromRGBO(14, 72, 114, 0.55);
  final Paint _shimmerBrightPaint = Paint()
    ..color = const Color.fromRGBO(103, 232, 249, 0.24)
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.0;
  final Paint _shimmerSoftPaint = Paint()
    ..color = const Color.fromRGBO(34, 211, 238, 0.14)
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.6;
  final Paint _shoreFoamPaint = Paint()
    ..color = const Color.fromRGBO(165, 243, 252, 0.34)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2;

  // Terraced canyon cliff paints (sunlit lip -> terracotta -> outer dark ridge).
  final Paint _cliffShoreLipPaint = Paint()..color = const Color(0xFFD97706);
  final Paint _cliffTerracePaint = Paint()..color = const Color(0xFF78350F);
  final Paint _cliffMidAccentPaint = Paint()..color = const Color(0xFF9A3412);
  final Paint _cliffOuterRidgePaint = Paint()..color = const Color(0xFF2B1D1A);
  final Paint _cliffDeepRidgePaint = Paint()..color = const Color(0xFF1E1B2E);
  final Paint _cliffRimHighlightPaint = Paint()
    ..color = const Color(0xFFF59E0B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  // Bridge road approach paints embedded into canyon banks.
  final Paint _roadAsphaltPaint = Paint()..color = const Color(0xFF1E293B);
  final Paint _roadStripePaint = Paint()
    ..color = const Color(0xFFF59E0B)
    ..strokeWidth = 1.6;

  // Center canyon island mesa paints.
  final Paint _islandRimPaint = Paint()..color = const Color(0xFFD97706);
  final Paint _islandMidPaint = Paint()..color = const Color(0xFF9A3412);
  final Paint _islandSummitPaint = Paint()..color = const Color(0xFF2B1D1A);

  @override
  void update(double dt) {
    super.update(dt);
    if (game.phase == GamePhase.playing) {
      _waterTime += dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final minY = game.cameraTopY - (kSliceHeight * 2.0);
    final maxY = game.cameraTopY + kWorldHeight + (kSliceHeight * 2.0);
    final totalHeight = maxY - minY;

    // 1. Deep river background & subtle central channel glow.
    canvas.drawRect(
      Rect.fromLTWH(0.0, minY, kWorldWidth, totalHeight),
      _riverDeepPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(kWorldWidth * 0.22, minY, kWorldWidth * 0.56, totalHeight),
      _riverCurrentPaint,
    );

    // 2. Parallax scrolling water shimmer dashes anchored to world Y bands.
    _renderWaterShimmers(canvas, minY, maxY);

    // 3. Visible procedural canyon slices.
    final slices = game.generator.slicesInRange(minY, maxY);
    if (slices.isEmpty) return;

    _renderCliffSide(canvas, slices, isLeft: true);
    _renderCliffSide(canvas, slices, isLeft: false);
    _renderBridgeApproaches(canvas, slices);
    _renderIslands(canvas, slices);
  }

  void _renderWaterShimmers(Canvas canvas, double minY, double maxY) {
    const rowSpacing = 36.0;
    final firstRow = (minY / rowSpacing).floor();
    final lastRow = (maxY / rowSpacing).ceil();

    for (var row = firstRow; row <= lastRow; row++) {
      final y = row * rowSpacing;
      // Deterministic hash per row for retro arcade water streaks.
      final hash1 = ((row * 73856093) ^ 0x5A17) & 0x7FFFFFFF;
      final hash2 = ((row * 19349663) ^ 0x2F91) & 0x7FFFFFFF;

      final wobble1 = math.sin(_waterTime * 2.6 + row * 0.7) * 5.0;
      final x1 = 44.0 + (hash1 % 260) + wobble1;
      final len1 = 14.0 + (hash1 % 16);
      canvas.drawLine(
        Offset(x1, y),
        Offset(x1 + len1, y),
        _shimmerBrightPaint,
      );

      final wobble2 = math.cos(_waterTime * 2.1 + row * 0.55) * 4.0;
      final x2 = 36.0 + (hash2 % 276) + wobble2;
      final len2 = 10.0 + (hash2 % 14);
      canvas.drawLine(
        Offset(x2, y + 16.0),
        Offset(x2 + len2, y + 16.0),
        _shimmerSoftPaint,
      );
    }
  }

  void _renderCliffSide(
    Canvas canvas,
    List<CanyonSlice> slices, {
    required bool isLeft,
  }) {
    // Slices are ordered from bottom-most (closest to 0) to top-most (most negative).
    final outerEdgeX = isLeft ? -4.0 : kWorldWidth + 4.0;
    final inwardSign = isLeft ? -1.0 : 1.0;

    final lipPath = Path();
    final terracePath = Path();
    final midAccentPath = Path();
    final darkRidgePath = Path();
    final deepRidgePath = Path();
    final shorelineStroke = Path();
    final foamStroke = Path();

    final firstBottomY = slices.first.worldY + kSliceHeight * 0.5;
    final lastTopY = slices.last.worldY - kSliceHeight * 1.5;

    lipPath.moveTo(outerEdgeX, firstBottomY);
    terracePath.moveTo(outerEdgeX, firstBottomY);
    midAccentPath.moveTo(outerEdgeX, firstBottomY);
    darkRidgePath.moveTo(outerEdgeX, firstBottomY);
    deepRidgePath.moveTo(outerEdgeX, firstBottomY);

    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final edgeX = isLeft ? slice.leftWallX : slice.rightWallX;
      final midY = slice.worldY - kSliceHeight * 0.5;

      // Subtle terraced step offsets create rich layered mesa strata.
      final strataRipple =
          math.sin((slice.worldY * 0.045) + (isLeft ? 0.0 : 1.7)) * 3.5;

      final terraceX = edgeX + inwardSign * (5.5 + strataRipple * 0.25);
      final midAccentX = edgeX + inwardSign * (13.0 + strataRipple * 0.55);
      final darkRidgeX = edgeX + inwardSign * (24.0 + strataRipple * 0.85);
      final deepRidgeX = edgeX + inwardSign * (39.0 + strataRipple);

      if (i == 0) {
        lipPath.lineTo(edgeX, firstBottomY);
        terracePath.lineTo(terraceX, firstBottomY);
        midAccentPath.lineTo(midAccentX, firstBottomY);
        darkRidgePath.lineTo(darkRidgeX, firstBottomY);
        deepRidgePath.lineTo(deepRidgeX, firstBottomY);
        shorelineStroke.moveTo(edgeX, firstBottomY);
        foamStroke.moveTo(edgeX - inwardSign * 2.5, firstBottomY);
      }

      lipPath.lineTo(edgeX, midY);
      terracePath.lineTo(terraceX, midY);
      midAccentPath.lineTo(midAccentX, midY);
      darkRidgePath.lineTo(darkRidgeX, midY);
      deepRidgePath.lineTo(deepRidgeX, midY);
      shorelineStroke.lineTo(edgeX, midY);
      foamStroke.lineTo(edgeX - inwardSign * 2.5, midY);

      if (i == slices.length - 1) {
        lipPath.lineTo(edgeX, lastTopY);
        terracePath.lineTo(terraceX, lastTopY);
        midAccentPath.lineTo(midAccentX, lastTopY);
        darkRidgePath.lineTo(darkRidgeX, lastTopY);
        deepRidgePath.lineTo(deepRidgeX, lastTopY);
        shorelineStroke.lineTo(edgeX, lastTopY);
        foamStroke.lineTo(edgeX - inwardSign * 2.5, lastTopY);
      }
    }

    lipPath
      ..lineTo(outerEdgeX, lastTopY)
      ..close();
    terracePath
      ..lineTo(outerEdgeX, lastTopY)
      ..close();
    midAccentPath
      ..lineTo(outerEdgeX, lastTopY)
      ..close();
    darkRidgePath
      ..lineTo(outerEdgeX, lastTopY)
      ..close();
    deepRidgePath
      ..lineTo(outerEdgeX, lastTopY)
      ..close();

    // Draw back-to-front: water foam -> sunlit shore -> terracotta -> dark ridge.
    canvas.drawPath(foamStroke, _shoreFoamPaint);
    canvas.drawPath(lipPath, _cliffShoreLipPaint);
    canvas.drawPath(terracePath, _cliffMidAccentPaint);
    canvas.drawPath(midAccentPath, _cliffTerracePaint);
    canvas.drawPath(darkRidgePath, _cliffOuterRidgePaint);
    canvas.drawPath(deepRidgePath, _cliffDeepRidgePaint);
    canvas.drawPath(shorelineStroke, _cliffRimHighlightPaint);
  }

  void _renderBridgeApproaches(Canvas canvas, List<CanyonSlice> slices) {
    for (final slice in slices) {
      if (!slice.isBridgeZone) continue;
      final index = (-slice.worldY / kSliceHeight).round();
      // Draw highway road entering canyon cliffs on the center bridge slice.
      if (index > 0 && index % 100 == 0) {
        final roadTop = slice.worldY - 11.0;
        const roadHeight = 22.0;

        // Left cliff highway approach.
        canvas.drawRect(
          Rect.fromLTWH(0.0, roadTop, slice.leftWallX + 4.0, roadHeight),
          _roadAsphaltPaint,
        );
        // Right cliff highway approach.
        canvas.drawRect(
          Rect.fromLTWH(
            slice.rightWallX - 4.0,
            roadTop,
            kWorldWidth - slice.rightWallX + 4.0,
            roadHeight,
          ),
          _roadAsphaltPaint,
        );

        // Amber highway center dashes on left & right banks.
        for (var x = 6.0; x < slice.leftWallX - 8.0; x += 18.0) {
          canvas.drawLine(
            Offset(x, slice.worldY),
            Offset(math.min(x + 10.0, slice.leftWallX - 4.0), slice.worldY),
            _roadStripePaint,
          );
        }
        for (var x = slice.rightWallX + 8.0; x < kWorldWidth - 6.0; x += 18.0) {
          canvas.drawLine(
            Offset(x, slice.worldY),
            Offset(math.min(x + 10.0, kWorldWidth - 2.0), slice.worldY),
            _roadStripePaint,
          );
        }
      }
    }
  }

  void _renderIslands(Canvas canvas, List<CanyonSlice> slices) {
    var i = 0;
    while (i < slices.length) {
      if (!slices[i].hasIsland) {
        i++;
        continue;
      }
      final start = i;
      while (i < slices.length && slices[i].hasIsland) {
        i++;
      }
      final run = slices.sublist(start, i);
      _drawIslandMesa(canvas, run);
    }
  }

  void _drawIslandMesa(Canvas canvas, List<CanyonSlice> run) {
    if (run.isEmpty) return;

    final outerPath = Path();
    final midPath = Path();
    final summitPath = Path();

    final bottomTipY = run.first.worldY + 4.0;
    final topTipY = run.last.worldY - kSliceHeight - 4.0;
    final bottomCenterX = (run.first.islandLeftX + run.first.islandRightX) * 0.5;
    final topCenterX = (run.last.islandLeftX + run.last.islandRightX) * 0.5;

    outerPath.moveTo(bottomCenterX, bottomTipY);
    midPath.moveTo(bottomCenterX, bottomTipY - 4.0);
    summitPath.moveTo(bottomCenterX, bottomTipY - 9.0);

    // Ascend left edge.
    for (final slice in run) {
      final midY = slice.worldY - kSliceHeight * 0.5;
      final w = slice.islandWidth;
      final midInset = math.min(4.5, w * 0.18);
      final summitInset = math.min(9.5, w * 0.34);

      outerPath.lineTo(slice.islandLeftX, midY);
      midPath.lineTo(slice.islandLeftX + midInset, midY);
      summitPath.lineTo(slice.islandLeftX + summitInset, midY);
    }

    outerPath.lineTo(topCenterX, topTipY);
    midPath.lineTo(topCenterX, topTipY + 4.0);
    summitPath.lineTo(topCenterX, topTipY + 9.0);

    // Descend right edge.
    for (var j = run.length - 1; j >= 0; j--) {
      final slice = run[j];
      final midY = slice.worldY - kSliceHeight * 0.5;
      final w = slice.islandWidth;
      final midInset = math.min(4.5, w * 0.18);
      final summitInset = math.min(9.5, w * 0.34);

      outerPath.lineTo(slice.islandRightX, midY);
      midPath.lineTo(slice.islandRightX - midInset, midY);
      summitPath.lineTo(slice.islandRightX - summitInset, midY);
    }

    outerPath.close();
    midPath.close();
    summitPath.close();

    canvas.drawPath(outerPath, _shoreFoamPaint);
    canvas.drawPath(outerPath, _islandRimPaint);
    canvas.drawPath(midPath, _islandMidPaint);
    canvas.drawPath(summitPath, _islandSummitPaint);
    canvas.drawPath(outerPath, _cliffRimHighlightPaint);
  }
}
