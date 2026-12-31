import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';
import '../rendering/pixel_art_painter.dart';
import 'player_jet_component.dart';

/// Rare collectible river crate that permanently boosts horizontal jet agility
/// during the active run. Bullets intentionally pass harmlessly over it!
class SpeedPackageComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  SpeedPackageComponent({
    required double startX,
    required this.worldY,
    required double initialScreenY,
    this.spawnId = 0,
  }) : super(
          position: Vector2(startX, initialScreenY),
          size: Vector2(30.0, 30.0),
          anchor: Anchor.center,
          priority: 9,
        );

  factory SpeedPackageComponent.fromDescriptor(
    SpawnDescriptor descriptor, {
    required double initialScreenY,
  }) {
    return SpeedPackageComponent(
      startX: descriptor.x,
      worldY: descriptor.worldY,
      initialScreenY: initialScreenY,
      spawnId: descriptor.id,
    );
  }

  final int spawnId;
  final double worldY;
  double _pulsePhase = 0.0;
  bool _collected = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    position.y = game.worldToScreenY(worldY);
    await add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isRemoved || isRemoving || _collected) return;
    if (game.phase != GamePhase.playing) return;

    position.y = game.worldToScreenY(worldY);

    if (position.y > kWorldHeight + 120.0) {
      removeFromParent();
      return;
    }

    _pulsePhase += dt * 6.5;
  }

  @override
  void render(Canvas canvas) {
    CanyonArtPainter.drawSpeedPackage(
      canvas,
      Size(size.x, size.y),
      pulsePhase: _pulsePhase,
    );
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    if (isRemoved || isRemoving || _collected) return;
    if (other.isRemoved || other.isRemoving) return;

    if (other is PlayerJetComponent) {
      _collected = true;
      removeFromParent();
      game.onSpeedPackageCollected(position.clone(), spawnId: spawnId);
    }
    // PlayerBoltComponent intentionally ignored so shots never destroy crates.
  }
}
