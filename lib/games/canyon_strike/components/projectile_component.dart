import 'dart:math' as math;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../rendering/pixel_art_painter.dart';

/// Guided retro laser bolt fired upward in fixed screen space.
///
/// Curves smoothly left/right ("falso") when the player steers the jet.
class PlayerBoltComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  PlayerBoltComponent({
    required Vector2 startPosition,
    double initialLateralVelocity = 0.0,
  })  : _lateralVelocity = initialLateralVelocity.clamp(-190.0, 190.0).toDouble(),
        super(
          position: startPosition,
          size: Vector2(6.0, 18.0),
          anchor: Anchor.center,
          priority: 15,
        );

  double _lateralVelocity;

  /// Horizontal velocity applied to the bolt in world units / second.
  double get lateralVelocity => _lateralVelocity;

  /// Applies horizontal steering guidance ("falso") from player movement.
  void applyCurveImpulse(double playerDx) {
    if (playerDx.abs() < 0.01) return;
    position.x = (position.x + (playerDx * 0.42))
        .clamp(6.0, kWorldWidth - 6.0)
        .toDouble();
    _lateralVelocity = (_lateralVelocity + (playerDx * 5.2))
        .clamp(-190.0, 190.0)
        .toDouble();
  }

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
    position.x = (position.x + (_lateralVelocity * dt))
        .clamp(6.0, kWorldWidth - 6.0)
        .toDouble();

    // Smoothly damp curve velocity back toward straight upward flight.
    _lateralVelocity *= math.exp(-3.8 * dt);
    if (_lateralVelocity.abs() < 0.5) {
      _lateralVelocity = 0.0;
    }

    // Subtle visual tilt aligned with flight curve vector.
    angle = math.atan2(_lateralVelocity, kBoltRelativeSpeed) * 0.65;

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

/// Zero-allocation retro pixel-spark radial burst & shockwave ring effect.
class ExplosionEffectComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame> {
  ExplosionEffectComponent({
    required Vector2 startPosition,
    this.big = false,
  })  : _duration = big ? 0.56 : 0.34,
        _sparkCount = big ? 16 : 9,
        _maxRadius = big ? 48.0 : 28.0,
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

  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _innerRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _corePaint = Paint()..isAntiAlias = false;
  final Paint _sparkPaint = Paint()..isAntiAlias = false;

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

    final ringRadius = _maxRadius * (0.22 + 0.88 * math.sqrt(t));
    _ringPaint
      ..color = Color.fromRGBO(250, 204, 21, fade * 0.86)
      ..strokeWidth = big ? 4.0 * fade + 1.0 : 2.6 * fade + 0.8;
    canvas.drawCircle(Offset.zero, ringRadius, _ringPaint);

    if (big) {
      final innerRingRadius = _maxRadius * (0.12 + 0.68 * t);
      _innerRingPaint
        ..color = Color.fromRGBO(249, 115, 22, fade * 0.72)
        ..strokeWidth = 2.6 * fade + 0.8;
      canvas.drawCircle(Offset.zero, innerRingRadius, _innerRingPaint);
    }

    if (t < 0.55) {
      final coreFade = (1.0 - (t / 0.55)).clamp(0.0, 1.0).toDouble();
      final coreR = _maxRadius * (0.42 * coreFade + 0.08);
      _corePaint.color = Color.fromRGBO(255, 251, 235, coreFade * 0.94);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: coreR * 1.6,
          height: coreR * 1.6,
        ),
        _corePaint,
      );
    }

    for (final spark in _sparks) {
      final dist = spark.speed * _elapsed * (1.0 - 0.35 * t);
      final sx = ((math.cos(spark.angle) * dist) / 2.0).round() * 2.0;
      final sy = ((math.sin(spark.angle) * dist) / 2.0).round() * 2.0;
      final sparkSize = spark.size * (0.50 + 0.50 * fade);

      if (spark.colorIndex == 0) {
        _sparkPaint.color = Color.fromRGBO(250, 204, 21, fade);
      } else if (spark.colorIndex == 1) {
        _sparkPaint.color = Color.fromRGBO(239, 68, 68, fade);
      } else {
        _sparkPaint.color = Color.fromRGBO(248, 250, 252, fade);
      }

      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(sx, sy),
          width: sparkSize,
          height: sparkSize,
        ),
        _sparkPaint,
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

/// Rising arcade floating score/status label with quantized [TextPainter]
/// caching so `layout()` runs only when alpha bucket changes (~10x instead of
/// 60x/sec).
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
  int _lastAlphaBucket = -1;
  TextPainter? _shadowPainter;
  TextPainter? _fillPainter;

  void _rebuildPainters(int alphaBucket) {
    final alpha = (alphaBucket / 10.0).clamp(0.0, 1.0).toDouble();
    _shadowPainter = TextPainter(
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

    _fillPainter = TextPainter(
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
  }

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
    final bucket = (alpha * 10.0).round().clamp(0, 10);
    if (bucket != _lastAlphaBucket || _fillPainter == null || _shadowPainter == null) {
      _lastAlphaBucket = bucket;
      _rebuildPainters(bucket);
    }

    final fill = _fillPainter!;
    final shadow = _shadowPainter!;
    final offset = Offset(-fill.width * 0.5, -fill.height * 0.5);
    shadow.paint(canvas, offset + const Offset(1.5, 1.5));
    fill.paint(canvas, offset);
  }
}
