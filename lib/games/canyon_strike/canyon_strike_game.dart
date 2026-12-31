import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/audio/sound_manager.dart';
import 'canyon_strike_config.dart';
import 'components/bridge_component.dart';
import 'components/canyon_terrain_component.dart';
import 'components/enemy_component.dart';
import 'components/fuel_depot_component.dart';
import 'components/player_jet_component.dart';
import 'components/projectile_component.dart';
import 'level/canyon_generator.dart';

/// Core Flame game engine for Canyon Wing (Vadi Akıncısı).
///
/// Uses a **fixed screen-space** 360x640 virtual portrait viewport anchored at
/// `(0, 0)`. The camera viewfinder NEVER moves; instead, the procedural river
/// world scrolls downward past the stationary bottom-anchored player jet via
/// [worldToScreenY] and [screenToWorldY].
class CanyonStrikeGame extends FlameGame
    with HasCollisionDetection, KeyboardEvents {
  CanyonStrikeGame({
    required SoundManager soundManager,
    required int initialHighScore,
    required bool initialAutoFire,
    required double dragSensitivity,
    this.onExitRequested,
    int? seed,
  })  : _soundManager = soundManager,
        _highScore = initialHighScore,
        _autoFire = initialAutoFire,
        _dragSensitivity = dragSensitivity.clamp(0.5, 2.5).toDouble(),
        _initialSeed = seed,
        _runSeed = seed ?? (DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF),
        super(
          camera: CameraComponent.withFixedResolution(
            width: kWorldWidth,
            height: kWorldHeight,
          ),
        ) {
    generator = CanyonGenerator(seed: _runSeed);
    hudState = ValueNotifier<CanyonHudState>(
      CanyonHudState.initial(
        highScore: initialHighScore,
        autoFire: initialAutoFire,
        sfxEnabled: soundManager.sfxEnabled,
      ),
    );
  }

  final SoundManager _soundManager;
  final VoidCallback? onExitRequested;
  final int? _initialSeed;

  late final ValueNotifier<CanyonHudState> hudState;
  late final CanyonGenerator generator;

  late CanyonTerrainComponent _terrain;
  late PlayerJetComponent _player;
  bool _worldReady = false;

  int _runSeed;
  GamePhase _phase = GamePhase.playing;
  SpeedMode _speedMode = SpeedMode.cruise;

  int _score = 0;
  int _highScore;
  bool _isNewHighScore = false;
  int _lives = kStartingLives;
  int _sector = 1;
  int _nextExtraLifeScore = kExtraLifeInterval;

  double _fuel = kMaxFuel;
  bool _refuelingThisFrame = false;
  bool _autoFire;
  double _dragSensitivity;

  // World-space Y currently aligned with the TOP of the fixed 640px screen.
  // Advances negatively as the player flies forward (up-river).
  double _cameraTopY = -kWorldHeight;
  double _checkpointY = 0.0;

  // Combat & input flags.
  double _fireCooldown = 0.0;
  bool _manualFiring = false;
  bool _spacePressed = false;
  bool _moveLeftPressed = false;
  bool _moveRightPressed = false;

  // Retained sector spawn descriptors so checkpoint respawn restores fuel &
  // encounters cleanly without duplicating cleared bridges.
  final List<SpawnDescriptor> _retainedSpawns = <SpawnDescriptor>[];
  final Set<int> _destroyedBridgeIds = <int>{};

  // Public read-only accessors for Flame components, overlays, and tests.
  GamePhase get phase => _phase;
  SpeedMode get speedMode => _speedMode;
  double get cameraTopY => _cameraTopY;
  double get cameraBottomY => _cameraTopY + kWorldHeight;
  double get currentScrollSpeed => _speedMode.speedForSector(_sector);
  double get playerScreenY => _worldReady ? _player.position.y : kPlayerFixedY;
  double get playerWorldY => screenToWorldY(playerScreenY);

  /// Converts a canyon world-space Y coordinate into fixed screen-space Y.
  double worldToScreenY(double worldY) => worldY - _cameraTopY;

  /// Converts a fixed screen-space Y coordinate into canyon world-space Y.
  double screenToWorldY(double screenY) => screenY + _cameraTopY;

  @override
  Color backgroundColor() => const Color(0xFF1D4ED8);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;
    camera.viewfinder.position = Vector2.zero();
    await _setupRun(freshSeed: false);
  }

  Future<void> _setupRun({required bool freshSeed}) async {
    if (freshSeed) {
      _runSeed = _initialSeed ??
          ((DateTime.now().microsecondsSinceEpoch ^ (_runSeed * 31)) &
              0x7FFFFFFF);
    }

    _phase = GamePhase.playing;
    _speedMode = SpeedMode.cruise;
    _score = 0;
    _isNewHighScore = false;
    _lives = kStartingLives;
    _sector = 1;
    _nextExtraLifeScore = kExtraLifeInterval;
    _fuel = kMaxFuel;
    _refuelingThisFrame = false;
    _fireCooldown = 0.0;
    _manualFiring = false;
    _spacePressed = false;
    _moveLeftPressed = false;
    _moveRightPressed = false;

    _cameraTopY = -kWorldHeight;
    _checkpointY = 0.0;
    _retainedSpawns.clear();
    _destroyedBridgeIds.clear();

    // Camera stays permanently locked to screen origin (0, 0).
    camera.viewfinder.anchor = Anchor.topLeft;
    camera.viewfinder.position = Vector2.zero();

    generator.reset(seed: _runSeed);
    generator.generateUpTo(_cameraTopY - kWorldHeight);

    _terrain = CanyonTerrainComponent();
    final startWorldY = screenToWorldY(kPlayerFixedY);
    final startX = _safeChannelCenterX(startWorldY);

    _player = PlayerJetComponent()..position = Vector2(startX, kPlayerFixedY);

    await world.add(_terrain);
    await world.add(_player);
    _worldReady = true;

    _spawnDrainedDescriptors();
    _emitHud();
  }

  double _safeChannelCenterX(double worldY) {
    final slice = generator.sliceAtWorldY(worldY);
    if (slice == null) return kWorldWidth * 0.5;
    if (slice.hasIsland) {
      final leftWidth = slice.islandLeftX - slice.leftWallX;
      final rightWidth = slice.rightWallX - slice.islandRightX;
      if (leftWidth >= rightWidth) {
        return (slice.leftWallX + slice.islandLeftX) * 0.5;
      }
      return (slice.islandRightX + slice.rightWallX) * 0.5;
    }
    return (slice.leftWallX + slice.rightWallX) * 0.5;
  }

  void _spawnDrainedDescriptors() {
    final descriptors = generator.drainSpawns();
    for (final descriptor in descriptors) {
      _retainedSpawns.add(descriptor);
      _spawnComponentForDescriptor(descriptor);
    }
  }

  void _spawnComponentForDescriptor(SpawnDescriptor descriptor) {
    final initialScreenY = worldToScreenY(descriptor.worldY);
    switch (descriptor.kind) {
      case SpawnKind.boat:
      case SpawnKind.chopper:
      case SpawnKind.striker:
        world.add(
          EnemyComponent.fromDescriptor(
            descriptor,
            initialScreenY: initialScreenY,
          ),
        );
        break;
      case SpawnKind.fuel:
        world.add(
          FuelDepotComponent.fromDescriptor(
            descriptor,
            initialScreenY: initialScreenY,
          ),
        );
        break;
      case SpawnKind.bridge:
        if (!_destroyedBridgeIds.contains(descriptor.id)) {
          world.add(
            BridgeComponent.fromDescriptor(
              descriptor,
              initialScreenY: initialScreenY,
            ),
          );
        }
        break;
    }
  }

  @override
  void update(double dt) {
    final clampedDt = dt.clamp(0.0, 0.05).toDouble();
    if (!_worldReady) {
      super.update(clampedDt);
      return;
    }

    if (_phase != GamePhase.playing) {
      // Allow explosions and floating labels to finish animating on game over.
      super.update(clampedDt);
      return;
    }

    // 1. Scroll the river world coordinate upward (toward negative worldY).
    _cameraTopY -= currentScrollSpeed * clampedDt;

    // 2. Keep player jet strictly anchored at the bottom of the screen.
    _player.position.y = kPlayerFixedY;

    // 3. Apply held keyboard horizontal steering.
    final moveAxis =
        (_moveRightPressed ? 1.0 : 0.0) - (_moveLeftPressed ? 1.0 : 0.0);
    if (moveAxis != 0.0) {
      final dx = moveAxis * kPlayerKeyboardSpeed * clampedDt;
      _movePlayerHorizontally(dx, bankFromDirection: moveAxis);
    }

    // 4. Generate terrain ahead & prune slices safely behind screen/checkpoint.
    generator.generateUpTo(_cameraTopY - kWorldHeight);
    _spawnDrainedDescriptors();

    final pruneAnchorY = math.max(_checkpointY, screenToWorldY(kWorldHeight));
    final pruneLimitY = pruneAnchorY + 420.0;
    generator.pruneBelow(pruneLimitY);
    _retainedSpawns.removeWhere((item) => item.worldY > pruneLimitY);

    // 5. Handle weapon firing (auto-fire or manual hold).
    if (_fireCooldown > 0.0) {
      _fireCooldown = math.max(0.0, _fireCooldown - clampedDt);
    }
    if ((_autoFire || _manualFiring || _spacePressed) && _fireCooldown <= 0.0) {
      _firePlayerBolt();
    }

    // 6. Reset per-frame refuel flag before child updates & collision sweep.
    _refuelingThisFrame = false;
    super.update(clampedDt);

    // Player may have died inside a collision callback during super.update.
    if (_phase != GamePhase.playing) {
      return;
    }

    // 7. Check player terrain collision against world-space canyon slices.
    if (!_player.isInvulnerable) {
      final rect = _player.terrainHitboxWorldRect;
      if (generator.isRectCollidingTerrain(
        rect.left,
        rect.top,
        rect.right,
        rect.bottom,
      )) {
        damagePlayer();
        return;
      }
    }

    // 8. Update fuel gauge (refill while overlapping depot, else drain).
    if (_refuelingThisFrame) {
      _fuel = (_fuel + kFuelRefillRate * clampedDt)
          .clamp(0.0, kMaxFuel)
          .toDouble();
      _soundManager.playRefuel();
    } else {
      _fuel = (_fuel - _speedMode.fuelDrainPerSecond * clampedDt)
          .clamp(0.0, kMaxFuel)
          .toDouble();
    }

    if (_fuel <= 0.0) {
      damagePlayer(outOfFuel: true);
      return;
    }
    if (_fuel < kLowFuelThreshold && !_refuelingThisFrame) {
      _soundManager.playFuelLow();
    }

    _emitHud();
  }

  void _movePlayerHorizontally(double dx, {double? bankFromDirection}) {
    const minX = kPlayerWidth * 0.5;
    const maxX = kWorldWidth - (kPlayerWidth * 0.5);
    _player.position.x = (_player.position.x + dx).clamp(minX, maxX).toDouble();
    if (bankFromDirection != null) {
      _player.setDirectionalBank(bankFromDirection);
    } else {
      _player.applyBankImpulse(dx);
    }
  }

  void _firePlayerBolt() {
    _fireCooldown = kPlayerFireCooldown;
    world.add(
      PlayerBoltComponent(
        startPosition: Vector2(
          _player.position.x,
          _player.position.y - (_player.size.y * 0.50),
        ),
      ),
    );
    _soundManager.playFire();
  }

  /// Called during collision sweep whenever the player overlaps a fuel depot.
  void markRefuelingThisFrame() {
    if (_phase == GamePhase.playing) {
      _refuelingThisFrame = true;
    }
  }

  /// Spawns a retro pixel explosion in screen space inside [world].
  void spawnExplosion(Vector2 screenPosition, {bool big = false}) {
    world.add(
      ExplosionEffectComponent(
        startPosition: screenPosition,
        big: big,
      ),
    );
  }

  /// Spawns a rising floating score or status text label in screen space.
  void spawnFloatingLabel(
    String text,
    Vector2 screenPosition, {
    int red = 251,
    int green = 191,
    int blue = 36,
    double fontSize = 13.0,
    double duration = 0.95,
  }) {
    world.add(
      FloatingScoreComponent(
        text: text,
        startPosition: screenPosition,
        red: red,
        green: green,
        blue: blue,
        fontSize: fontSize,
        duration: duration,
      ),
    );
  }

  /// Handles enemy destruction by a player plasma bolt.
  void onEnemyDestroyed(EnemyComponent enemy) {
    final points = enemy.scoreValue;
    _addScore(points);
    spawnExplosion(enemy.position.clone());
    spawnFloatingLabel('+$points', enemy.position.clone());
    _soundManager.playExplosion();
    _emitHud();
  }

  /// Handles fuel depot destruction by a player plasma bolt.
  void onFuelDepotDestroyed(Vector2 screenPosition) {
    _addScore(kScoreFuelDestroy);
    spawnExplosion(screenPosition, big: true);
    spawnFloatingLabel(
      '+$kScoreFuelDestroy',
      screenPosition,
      red: 34,
      green: 211,
      blue: 238,
    );
    _soundManager.playExplosion();
    _emitHud();
  }

  /// Handles non-fatal hit on a multi-HP sector bridge.
  void onBridgeDamaged(Vector2 screenPosition) {
    spawnExplosion(screenPosition);
    _soundManager.playExplosion();
  }

  /// Handles complete destruction of a checkpoint sector bridge.
  void onBridgeDestroyed(BridgeComponent bridge) {
    _destroyedBridgeIds.add(bridge.spawnId);
    final points = kScoreBridgeBase + (bridge.sector * kScoreBridgeSectorBonus);
    _addScore(points);

    // Chained multi-explosion across the span in screen space.
    final center = bridge.position.clone();
    final spread = bridge.size.x * 0.30;
    spawnExplosion(Vector2(center.x - spread, center.y));
    spawnExplosion(center, big: true);
    spawnExplosion(Vector2(center.x + spread, center.y));

    _sector = bridge.sector + 1;
    // Save checkpoint in canyon WORLD coordinates so respawn aligns cleanly.
    _checkpointY = bridge.worldY;

    spawnFloatingLabel(
      '+$points',
      Vector2(center.x, center.y - 12.0),
      red: 251,
      green: 191,
      blue: 36,
      fontSize: 15.0,
      duration: 1.15,
    );
    spawnFloatingLabel(
      'SEKTÖR $_sector!',
      Vector2(kWorldWidth * 0.5, center.y - 42.0),
      red: 34,
      green: 211,
      blue: 238,
      fontSize: 18.0,
      duration: 1.55,
    );

    _soundManager.playCheckpoint();
    _emitHud();
  }

  /// Applies fatal damage to the player jet, triggering checkpoint respawn or
  /// game over when no lives remain.
  void damagePlayer({bool outOfFuel = false}) {
    if (_phase != GamePhase.playing) return;
    if (!outOfFuel && _player.isInvulnerable) return;

    final crashPos = _player.position.clone();
    spawnExplosion(crashPos, big: true);
    _soundManager.playExplosion();

    if (outOfFuel) {
      spawnFloatingLabel(
        'YAKIT BİTTİ!',
        Vector2(crashPos.x, crashPos.y - 18.0),
        red: 239,
        green: 68,
        blue: 68,
        fontSize: 14.0,
        duration: 1.2,
      );
    }

    _lives -= 1;
    if (_lives <= 0) {
      _lives = 0;
      _phase = GamePhase.gameOver;
      _refuelingThisFrame = false;
      _manualFiring = false;
      _spacePressed = false;
      _moveLeftPressed = false;
      _moveRightPressed = false;
      if (!_player.isRemoved && !_player.isRemoving) {
        _player.removeFromParent();
      }
      _soundManager.playGameOver();
      _emitHud();
      return;
    }

    _respawnAtCheckpoint();
  }

  void _respawnAtCheckpoint() {
    _speedMode = SpeedMode.cruise;
    _fuel = kMaxFuel;
    _refuelingThisFrame = false;
    _fireCooldown = 0.25;

    if (_checkpointY >= 0.0) {
      _cameraTopY = -kWorldHeight;
    } else {
      _cameraTopY = (_checkpointY - 96.0) - kPlayerFixedY;
    }

    // Keep camera locked at screen origin.
    camera.viewfinder.position = Vector2.zero();

    generator.generateUpTo(_cameraTopY - kWorldHeight);
    final freshSpawns = generator.drainSpawns();
    _retainedSpawns.addAll(freshSpawns);

    final respawnWorldY = screenToWorldY(kPlayerFixedY);
    final spawnX = _safeChannelCenterX(respawnWorldY);
    _player.position.setValues(spawnX, kPlayerFixedY);
    _player.bank = 0.0;
    _player.setInvulnerable(kRespawnInvulnerabilitySeconds);

    // Clear active hazards & bolts, then restore retained sector entities
    // safely ahead of the respawn point so fuel depots and bridges stay intact.
    final toRemove = world.children
        .where(
          (c) =>
              c is EnemyComponent ||
              c is FuelDepotComponent ||
              c is BridgeComponent ||
              c is PlayerBoltComponent,
        )
        .toList();
    if (toRemove.isNotEmpty) {
      world.removeAll(toRemove);
    }

    for (final descriptor in _retainedSpawns) {
      if (descriptor.kind == SpawnKind.bridge) {
        if (descriptor.worldY < respawnWorldY - 60.0 &&
            !_destroyedBridgeIds.contains(descriptor.id)) {
          _spawnComponentForDescriptor(descriptor);
        }
      } else if (descriptor.kind == SpawnKind.fuel) {
        if (descriptor.worldY < respawnWorldY - 80.0) {
          _spawnComponentForDescriptor(descriptor);
        }
      } else {
        // Keep immediate zone around respawn clear of enemies.
        if (descriptor.worldY < respawnWorldY - 240.0) {
          _spawnComponentForDescriptor(descriptor);
        }
      }
    }

    spawnFloatingLabel(
      'KONTROL NOKTASI',
      Vector2(kWorldWidth * 0.5, kPlayerFixedY - 46.0),
      red: 34,
      green: 211,
      blue: 238,
      fontSize: 13.0,
      duration: 1.25,
    );
    _emitHud();
  }

  void _addScore(int points) {
    if (points <= 0) return;
    _score += points;
    if (_score > _highScore) {
      _highScore = _score;
      _isNewHighScore = true;
    }
    while (_score >= _nextExtraLifeScore) {
      _nextExtraLifeScore += kExtraLifeInterval;
      if (_lives < kMaxLives) {
        _lives += 1;
        spawnFloatingLabel(
          '+1 CAN!',
          Vector2(_player.position.x, _player.position.y - 36.0),
          red: 16,
          green: 185,
          blue: 129,
          fontSize: 15.0,
          duration: 1.35,
        );
        _soundManager.playCheckpoint();
      }
    }
  }

  /// Applies a horizontal touch drag delta expressed in virtual world pixels.
  void applyHorizontalDrag(double worldDx) {
    if (!_worldReady || _phase != GamePhase.playing) return;
    if (_player.isRemoved || _player.isRemoving) return;
    final scaledDx = worldDx * _dragSensitivity;
    _movePlayerHorizontally(scaledDx);
  }

  /// Selects active throttle tier (`slow`, `cruise`, or `boost`).
  void setThrottle(SpeedMode mode) {
    if (_speedMode == mode) return;
    _speedMode = mode;
    _emitHud();
  }

  /// Sets manual fire hold state (from on-screen Fire button).
  void setManualFiring(bool firing) {
    _manualFiring = firing;
  }

  /// Toggles continuous auto-fire mode.
  void toggleAutoFire() {
    _autoFire = !_autoFire;
    _emitHud();
  }

  /// Toggles sound effects enabled state.
  void toggleSfx() {
    _soundManager.sfxEnabled = !_soundManager.sfxEnabled;
    _emitHud();
  }

  /// Synchronizes live player settings from Riverpod into the active game.
  void syncSettings({
    bool? sfxEnabled,
    bool? autoFire,
    double? dragSensitivity,
  }) {
    if (sfxEnabled != null) {
      _soundManager.sfxEnabled = sfxEnabled;
    }
    if (autoFire != null) {
      _autoFire = autoFire;
    }
    if (dragSensitivity != null) {
      _dragSensitivity = dragSensitivity.clamp(0.5, 2.5).toDouble();
    }
    _emitHud();
  }

  /// Updates the known stored high score if loaded asynchronously after launch.
  void updateInitialHighScore(int loadedHighScore) {
    if (loadedHighScore > _highScore) {
      _highScore = loadedHighScore;
      _emitHud();
    }
  }

  /// Pauses active gameplay and freezes the Flame loop.
  void pauseGame() {
    if (_phase != GamePhase.playing) return;
    _phase = GamePhase.paused;
    _manualFiring = false;
    _spacePressed = false;
    _moveLeftPressed = false;
    _moveRightPressed = false;
    _emitHud();
    pauseEngine();
  }

  /// Resumes gameplay from paused state.
  void resumeGame() {
    if (_phase != GamePhase.paused) return;
    _phase = GamePhase.playing;
    _emitHud();
    resumeEngine();
  }

  /// Resets the entire world and begins a fresh run immediately.
  Future<void> restartGame() async {
    if (paused) {
      resumeEngine();
    }
    _worldReady = false;
    final existing = world.children.toList();
    if (existing.isNotEmpty) {
      world.removeAll(existing);
    }
    await _setupRun(freshSeed: true);
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    // Never steal keyboard input while typing pilot callsign on Game Over.
    if (_phase == GamePhase.gameOver) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final isDown = event is KeyDownEvent;
    final isRepeat = event is KeyRepeatEvent;

    if (key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.escape) {
      if (isDown && !isRepeat) {
        if (_phase == GamePhase.playing) {
          pauseGame();
        } else if (_phase == GamePhase.paused) {
          resumeGame();
        }
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.keyA) {
      _moveLeftPressed = keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
          keysPressed.contains(LogicalKeyboardKey.keyA);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      _moveRightPressed = keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
          keysPressed.contains(LogicalKeyboardKey.keyD);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      if (isDown && !isRepeat && _phase == GamePhase.playing) {
        if (_speedMode == SpeedMode.slow) {
          setThrottle(SpeedMode.cruise);
        } else if (_speedMode == SpeedMode.cruise) {
          setThrottle(SpeedMode.boost);
        }
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      if (isDown && !isRepeat && _phase == GamePhase.playing) {
        if (_speedMode == SpeedMode.boost) {
          setThrottle(SpeedMode.cruise);
        } else if (_speedMode == SpeedMode.cruise) {
          setThrottle(SpeedMode.slow);
        }
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.space) {
      _spacePressed = keysPressed.contains(LogicalKeyboardKey.space);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _emitHud() {
    final next = CanyonHudState(
      phase: _phase,
      score: _score,
      highScore: _highScore,
      fuel: _fuel,
      lives: _lives,
      sector: _sector,
      speedMode: _speedMode,
      isRefueling: _refuelingThisFrame,
      isFuelLow: _fuel < kLowFuelThreshold && _fuel > 0.0,
      autoFire: _autoFire,
      sfxEnabled: _soundManager.sfxEnabled,
      isNewHighScore: _isNewHighScore,
    );
    if (hudState.value != next) {
      hudState.value = next;
    }
  }
}
