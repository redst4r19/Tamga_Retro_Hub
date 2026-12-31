import 'dart:math' as math;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';
import '../rendering/pixel_art_painter.dart';
import 'player_jet_component.dart';
import 'projectile_component.dart';

/// Enemy unit archetype rendered via [CanyonArtPainter].
enum EnemyType {
  patrolBoat,
  chopper,
  strikerJet,
}

/// Horizontally patrolling canyon enemy anchored to canyon [worldY] and
/// mapped into fixed screen space every tick.
class EnemyComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  EnemyComponent({
    required this.enemyType,
    required double startX,
    required this.worldY,
    required double initialScreenY,
    required this.facingRight,
    required this.patrolMinX,
    required this.patrolMaxX,
    required this.sector,
  }) : super(
          position: Vector2(startX, initialScreenY),
          size: _sizeFor(enemyType),
          anchor: Anchor.center,
          priority: 10,
        );

  factory EnemyComponent.fromDescriptor(
    SpawnDescriptor descriptor, {
    required double initialScreenY,
  }) {
    final EnemyType type;
    switch (descriptor.kind) {
      case SpawnKind.boat:
        type = EnemyType.patrolBoat;
        break;
      case SpawnKind.chopper:
        type = EnemyType.chopper;
        break;
      case SpawnKind.striker:
        type = EnemyType.strikerJet;
        break;
      case SpawnKind.fuel:
      case SpawnKind.speedBoost:
      case SpawnKind.bridge:
        type = EnemyType.patrolBoat;
        break;
    }
    return EnemyComponent(
      enemyType: type,
      startX: descriptor.x,
      worldY: descriptor.worldY,
      initialScreenY: initialScreenY,
      facingRight: descriptor.facingRight,
      patrolMinX: descriptor.patrolMinX,
      patrolMaxX: descriptor.patrolMaxX,
      sector: descriptor.sector,
    );
  }

  static Vector2 _sizeFor(EnemyType type) {
    switch (type) {
      case EnemyType.patrolBoat:
        return Vector2(46.0, 22.0);
      case EnemyType.chopper:
        return Vector2(40.0, 30.0);
      case EnemyType.strikerJet:
        return Vector2(38.0, 26.0);
    }
  }

  final EnemyType enemyType;
  final double worldY;
  final double patrolMinX;
  final double patrolMaxX;
  final int sector;

  bool facingRight;
  double _animPhase = 0.0;
  bool _destroyed = false;

  int get scoreValue {
    switch (enemyType) {
      case EnemyType.patrolBoat:
        return kScoreBoat;
      case EnemyType.chopper:
        return kScoreChopper;
      case EnemyType.strikerJet:
        return kScoreStriker;
    }
  }

  double get _patrolSpeed {
    final sectorStep = math.max(0, sector - 1);
    switch (enemyType) {
      case EnemyType.patrolBoat:
        return math.min(82.0, 36.0 + sectorStep * 6.0);
      case EnemyType.chopper:
        return math.min(126.0, 62.0 + sectorStep * 8.0);
      case EnemyType.strikerJet:
        return math.min(205.0, 128.0 + sectorStep * 12.0);
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    position.y = game.worldToScreenY(worldY);
    await add(
      RectangleHitbox(
        position: Vector2(2.0, 2.0),
        size: Vector2(size.x - 4.0, size.y - 4.0),
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isRemoved || isRemoving || _destroyed) return;
    if (game.phase != GamePhase.playing) return;

    position.y = game.worldToScreenY(worldY);

    // Cull once far below the fixed screen viewport.
    if (position.y > kWorldHeight + 110.0) {
      removeFromParent();
      return;
    }

    // Activate patrol once approaching the top of the viewport.
    final isActive = position.y >= -120.0;
    if (!isActive) return;

    _animPhase += dt * (enemyType == EnemyType.chopper ? 22.0 : 9.0);

    final halfW = size.x * 0.5;
    final minBound = patrolMinX + halfW;
    final maxBound = patrolMaxX - halfW;

    if (maxBound > minBound + 2.0) {
      final direction = facingRight ? 1.0 : -1.0;
      position.x += direction * _patrolSpeed * dt;
      if (position.x >= maxBound) {
        position.x = maxBound;
        facingRight = false;
      } else if (position.x <= minBound) {
        position.x = minBound;
        facingRight = true;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final drawSize = Size(size.x, size.y);
    switch (enemyType) {
      case EnemyType.patrolBoat:
        CanyonArtPainter.drawPatrolBoat(
          canvas,
          drawSize,
          wakePhase: _animPhase,
          facingRight: facingRight,
        );
        break;
      case EnemyType.chopper:
        CanyonArtPainter.drawChopper(
          canvas,
          drawSize,
          rotorPhase: _animPhase,
          facingRight: facingRight,
        );
        break;
      case EnemyType.strikerJet:
        CanyonArtPainter.drawStrikerJet(
          canvas,
          drawSize,
          facingRight: facingRight,
        );
        break;
    }
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    if (isRemoved || isRemoving || _destroyed) return;
    if (other.isRemoved || other.isRemoving) return;

    if (other is PlayerBoltComponent) {
      _destroyed = true;
      other.removeFromParent();
      removeFromParent();
      game.onEnemyDestroyed(this);
    } else if (other is PlayerJetComponent) {
      _destroyed = true;
      removeFromParent();
      game.spawnExplosion(position.clone());
      game.damagePlayer();
    }
  }
}
