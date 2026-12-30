import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';
import '../rendering/pixel_art_painter.dart';
import 'player_jet_component.dart';
import 'projectile_component.dart';

/// Reinforced sector checkpoint bridge spanning the narrowed canyon throat.
///
/// Destroying the bridge awards sector bonus points, triggers chained
/// explosions, advances the active sector, and locks the respawn checkpoint.
class BridgeComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  BridgeComponent({
    required Vector2 startPosition,
    required double bridgeWidth,
    required this.sector,
    this.spawnId = 0,
  })  : maxHp = sector == 1 ? 1 : (sector <= 3 ? 2 : 3),
        hp = sector == 1 ? 1 : (sector <= 3 ? 2 : 3),
        super(
          position: startPosition,
          size: Vector2(bridgeWidth, 30.0),
          anchor: Anchor.center,
          priority: 9,
        );

  factory BridgeComponent.fromDescriptor(SpawnDescriptor descriptor) {
    return BridgeComponent(
      startPosition: Vector2(descriptor.x, descriptor.worldY),
      bridgeWidth: descriptor.bridgeWidth > 0 ? descriptor.bridgeWidth : 132.0,
      sector: descriptor.sector,
      spawnId: descriptor.id,
    );
  }

  final int spawnId;
  final int sector;
  final int maxHp;
  int hp;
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

    if (position.y > game.cameraBottomY + 200.0) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    CanyonArtPainter.drawBridge(
      canvas,
      Size(size.x, size.y),
      width: size.x,
      hp: hp,
      maxHp: maxHp,
    );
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
      other.removeFromParent();
      hp -= 1;
      if (hp <= 0) {
        _destroyed = true;
        removeFromParent();
        game.onBridgeDestroyed(this);
      } else {
        game.onBridgeDamaged(position.clone());
      }
    } else if (other is PlayerJetComponent) {
      game.damagePlayer();
    }
  }
}
