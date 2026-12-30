import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';
import '../rendering/pixel_art_painter.dart';
import 'player_jet_component.dart';
import 'projectile_component.dart';

/// Floating river fuel depot that refills player fuel on overlap or awards
/// bonus points when destroyed by plasma bolts.
class FuelDepotComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  FuelDepotComponent({required Vector2 startPosition})
      : super(
          position: startPosition,
          size: Vector2(32.0, 46.0),
          anchor: Anchor.center,
          priority: 8,
        );

  factory FuelDepotComponent.fromDescriptor(SpawnDescriptor descriptor) {
    return FuelDepotComponent(
      startPosition: Vector2(descriptor.x, descriptor.worldY),
    );
  }

  double _pulsePhase = 0.0;
  bool _destroyed = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isRemoved || isRemoving || _destroyed) return;
    if (game.phase != GamePhase.playing) return;

    if (position.y > game.cameraBottomY + 120.0) {
      removeFromParent();
      return;
    }

    _pulsePhase += dt * 5.2;
  }

  @override
  void render(Canvas canvas) {
    CanyonArtPainter.drawFuelDepot(
      canvas,
      Size(size.x, size.y),
      pulsePhase: _pulsePhase,
    );
  }

  @override
  void onCollision(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollision(intersectionPoints, other);
    if (isRemoved || isRemoving || _destroyed) return;
    if (other.isRemoved || other.isRemoving) return;

    if (other is PlayerJetComponent) {
      game.markRefuelingThisFrame();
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
      game.onFuelDepotDestroyed(position.clone());
    }
  }
}
