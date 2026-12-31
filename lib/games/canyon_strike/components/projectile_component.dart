import 'dart:math' as math;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../rendering/pixel_art_painter.dart';

/// High-velocity upward retro laser bolt fired in fixed screen space.
class PlayerBoltComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  PlayerBoltComponent({required Vector2 startPosition})
      : super(
          position: startPosition,
          size: Vector2(6.0, 18.0),
          anchor: Anchor.center,
          priority: 15,
        );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isRemoved || isRemoving) return;
    if (game.phase != GamePhase.playing) return;

    position.y -= kBoltRelativeSpeed * dt;

    // Remove once past the top of the fixed screen viewport.
    if (position.y < -28.0) {
      removeFromParent();
      return;
    }

    // Bolts dissipate cleanly if fired into solid canyon banks or islands.
    final halfW = size.x * 0.5;
    final halfH = size.y * 0.5;
    final worldY = game.screenToWorldY(position.y);
    if (game.generator.isRectCollidingTerrain(
      position.x - halfW,
      worldY - halfH,
      position.x + halfW,
      worldY + halfH,
    )) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    CanyonArtPainter.drawPlasmaBolt(canvas, Size(size.x, size.y));
  }
}

/// Retro pixel-spark radial burst & expanding shockwave ring effect that drifts
/// gently downward with river scrolling so blasts stay grounded in the canyon.
class ExplosionEffectComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame> {
  ExplosionEffectComponent({
    required Vector2 startPosition,
    this.big = false,
  })  : _duration = big ? 0.56 : 0.34,
        _sparkCount = big ? 18 : 10,
        _maxRadius = big ? 50.0 : 28.0,
        super(
          position: startPosition,
          anchor: Anchor.center,
          priority: 25,
        ) {
    final seed = ((startPosition.x * 31).round() ^
            (startPosition.y * 17).round() ^
            (big ? 0x9E37 : 0x4C11)) &
        0x7FFFFFFF;
    final rng = math.Random(seed);
    _sparks = List<_ExplosionSpark>.generate(_sparkCount, (i) {
      final baseAngle = (i / _sparkCount) * math.pi * 2.0;
      final jitter = (rng.nextDouble() - 0.5) * 0.45;
      final speed = (_maxRadius * (0.75 + rng.nextDouble() * 0.65)) / _duration;
      final sizePx = (big ? 4.0 : 3.0) + rng.nextDouble() * (big ? 3.5 : 2.0);
      final colorIdx = i % 3;
      return _ExplosionSpark(
        angle: baseAngle + jitter,
        speed: speed,
        size: sizePx,
        colorIndex: colorIdx,
      );
    });
  }

  final bool big;
  final double _duration;
  final int _sparkCount;
  final double _maxRadius;
  late final List<_ExplosionSpark> _sparks;

  double _elapsed = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (game.phase == GamePhase.playing) {
      position.y += game.currentScrollSpeed * 0.45 * dt;
    }
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final t = (_elapsed / _duration).clamp(0.0, 1.0).toDouble();
    final fade = (1.0 - t).clamp(0.0, 1.0).toDouble();

    // 1. Expanding outer retro shockwave ring.
    final ringRadius = _maxRadius * (0.22 + 0.88 * math.sqrt(t));
    final ringPaint = Paint()
      ..color = Color.fromRGBO(250, 204, 21, fade * 0.86)
      ..style = PaintingStyle.stroke
      ..isAntiAlias = false
      ..strokeWidth = big ? 4.0 * fade + 1.0 : 2.6 * fade + 0.8;
    canvas.drawCircle(Offset.zero, ringRadius, ringPaint);

    // 2. Secondary orange blast ring on big explosions.
    if (big) {
      final innerRingRadius = _maxRadius * (0.12 + 0.68 * t);
      canvas.drawCircle(
        Offset.zero,
        innerRingRadius,
        Paint()
          ..color = Color.fromRGBO(249, 115, 22, fade * 0.72)
          ..style = PaintingStyle.stroke
          ..isAntiAlias = false
          ..strokeWidth = 2.6 * fade + 0.8,
      );
    }

    // 3. Hot central pixelated flash core.
    if (t < 0.55) {
      final coreFade = (1.0 - (t / 0.55)).clamp(0.0, 1.0).toDouble();
      final coreR = _maxRadius * (0.42 * coreFade + 0.08);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: coreR * 1.6, height: coreR * 1.6),
        Paint()
          ..color = Color.fromRGBO(255, 251, 235, coreFade * 0.94)
          ..isAntiAlias = false,
      );
    }

    // 4. Radial chunky retro square pixel sparks.
    for (final spark in _sparks) {
      final dist = spark.speed * _elapsed * (1.0 - 0.35 * t);
      final sx = ((math.cos(spark.angle) * dist) / 2.0).round() * 2.0;
      final sy = ((math.sin(spark.angle) * dist) / 2.0).round() * 2.0;
      final sparkSize = spark.size * (0.50 + 0.50 * fade);

      final Color sparkColor;
      if (spark.colorIndex == 0) {
        sparkColor = Color.fromRGBO(250, 204, 21, fade);
      } else if (spark.colorIndex == 1) {
        sparkColor = Color.fromRGBO(239, 68, 68, fade);
      } else {
        sparkColor = Color.fromRGBO(248, 250, 252, fade);
      }

      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(sx, sy),
          width: sparkSize,
          height: sparkSize,
        ),
        Paint()
          ..color = sparkColor
          ..isAntiAlias = false,
      );
    }
  }
}

class _ExplosionSpark {
  const _ExplosionSpark({
    required this.angle,
    required this.speed,
    required this.size,
    required this.colorIndex,
  });

  final double angle;
  final double speed;
  final double size;
  final int colorIndex;
}

/// Rising crisp arcade floating score/status label with dark outline shadow.
class FloatingScoreComponent extends PositionComponent {
  FloatingScoreComponent({
    required this.text,
    required Vector2 startPosition,
    this.red = 250,
    this.green = 204,
    this.blue = 21,
    this.fontSize = 13.0,
    this.duration = 0.95,
  }) : super(
          position: startPosition,
          anchor: Anchor.center,
          priority: 30,
        );

  final String text;
  final int red;
  final int green;
  final int blue;
  final double fontSize;
  final double duration;

  double _elapsed = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= 42.0 * dt;
    if (_elapsed >= duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final t = (_elapsed / duration).clamp(0.0, 1.0).toDouble();
    final alpha = t < 0.25 ? 1.0 : ((1.0 - t) / 0.75).clamp(0.0, 1.0).toDouble();

    final shadowPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Color.fromRGBO(9, 16, 30, alpha * 0.95),
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.9,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final fillPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Color.fromRGBO(red, green, blue, alpha),
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.9,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final offset = Offset(-fillPainter.width * 0.5, -fillPainter.height * 0.5);
    shadowPainter.paint(canvas, offset + const Offset(1.5, 1.5));
    fillPainter.paint(canvas, offset);
  }
}
