import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';
import '../rendering/pixel_art_painter.dart';
import 'fuel_depot_component.dart';

/// Player-controlled retro interceptor jet anchored at the bottom of the fixed
/// 360x640 viewport with forgiving inner hitbox and banking animations.
class PlayerJetComponent extends PositionComponent
    with HasGameReference<CanyonStrikeGame>, CollisionCallbacks {
  PlayerJetComponent()
      : super(
          size: Vector2(kPlayerWidth, kPlayerHeight),
          anchor: Anchor.center,
          priority: 20,
        );

  static const double _hitboxInsetX = 9.0;
  static const double _hitboxInsetY = 8.0;
  static const double _hitboxWidth = 30.0;
  static const double _hitboxHeight = 34.0;

  double bank = 0.0;
  double _targetBank = 0.0;
  double _thrusterPhase = 0.0;
  double _invulnerableTimer = 0.0;

  bool get isInvulnerable => _invulnerableTimer > 0.0;

  /// Canyon **world-space** AABB matching the slightly forgiving inner hitbox.
  Rect get terrainHitboxWorldRect {
    final originX = position.x - (size.x * 0.5) + _hitboxInsetX;
    final originY =
        game.screenToWorldY(position.y) - (size.y * 0.5) + _hitboxInsetY;
    return Rect.fromLTWH(originX, originY, _hitboxWidth, _hitboxHeight);
  }

  /// Grants temporary post-respawn invulnerability blink.
  void setInvulnerable([double duration = kRespawnInvulnerabilitySeconds]) {
    _invulnerableTimer = duration > 0.0 ? duration : 0.0;
  }

  /// Feeds horizontal steering motion to animate smooth wing roll banking.
  void applyBankImpulse(double deltaX) {
    if (deltaX.abs() < 0.05) return;
    _targetBank = (deltaX * 0.14).clamp(-1.0, 1.0).toDouble();
  }

  /// Sets an explicit directional bank target (e.g. from held keyboard keys).
  void setDirectionalBank(double direction) {
    _targetBank = direction.clamp(-1.0, 1.0).toDouble();
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(
      RectangleHitbox(
        position: Vector2(_hitboxInsetX, _hitboxInsetY),
        size: Vector2(_hitboxWidth, _hitboxHeight),
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (game.phase != GamePhase.playing) return;

    final thrusterRate = game.speedMode == SpeedMode.boost
        ? 28.0
        : (game.speedMode == SpeedMode.slow ? 14.0 : 20.0);
    _thrusterPhase += dt * thrusterRate;

    // Smoothly approach target bank then spring back toward level flight.
    final blend = (dt * 12.0).clamp(0.0, 1.0).toDouble();
    bank += (_targetBank - bank) * blend;
    _targetBank *= (1.0 - (dt * 10.0)).clamp(0.0, 1.0).toDouble();
    if (bank.abs() < 0.01 && _targetBank.abs() < 0.01) {
      bank = 0.0;
      _targetBank = 0.0;
    }

    if (_invulnerableTimer > 0.0) {
      _invulnerableTimer -= dt;
      if (_invulnerableTimer < 0.0) {
        _invulnerableTimer = 0.0;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final blink = isInvulnerable && ((_invulnerableTimer * 14.0).floor().isEven);
    CanyonArtPainter.drawPlayerJet(
      canvas,
      Size(size.x, size.y),
      bank: bank,
      thrusterPhase: _thrusterPhase,
      invincibleBlink: blink,
    );
  }

  @override
  void onCollision(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollision(intersectionPoints, other);
    if (isRemoved || isRemoving || other.isRemoved || other.isRemoving) return;

    if (other is FuelDepotComponent) {
      game.markRefuelingThisFrame();
    }
  }
}
