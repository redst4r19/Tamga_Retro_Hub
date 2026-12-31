import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../level/canyon_generator.dart';
import '../rendering/pixel_art_painter.dart';
import 'player_jet_component.dart';
import 'projectile_component.dart';

/// Reinforced sector checkpoint bridge anchored to canyon [worldY] spanning
/// the narrowed river throat.
class BridgeComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  BridgeComponent({
    required double startX,
    required this.worldY,
    required double initialScreenY,
    required double bridgeWidth,
    required this.sector,
    this.spawnId = 0,
  })  : maxHp = sector == 1 ? 1 : (sector <= 3 ? 2 : 3),
        hp = sector == 1 ? 1 : (sector <= 3 ? 2 : 3),
        super(
          position: Vector2(startX, initialScreenY),
          size: Vector2(bridgeWidth, 34.0),
          anchor: Anchor.center,
          priority: 9,
        );

  factory BridgeComponent.fromDescriptor(
    SpawnDescriptor descriptor, {
    required double initialScreenY,
  }) {
    return BridgeComponent(
      startX: descriptor.x,
      worldY: descriptor.worldY,
      initialScreenY: initialScreenY,
      bridgeWidth: descriptor.bridgeWidth > 0 ? descriptor.bridgeWidth : 132.0,
      sector: descriptor.sector,
      spawnId: descriptor.id,
    );
  }

  final int spawnId;
  final int sector;
  final int maxHp;
  final double worldY;
  int hp;
  bool _destroyed = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    position.y = game.worldToScreenY(worldY);
    await add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isRemoved || isRemoving || _destroyed) return;
    if (game.phase != GamePhase.playing) return;

    position.y = game.worldToScreenY(worldY);

    if (position.y > kWorldHeight + 200.0) {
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
