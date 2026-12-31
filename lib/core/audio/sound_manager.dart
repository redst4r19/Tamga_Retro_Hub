import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_score_repository.dart';

/// Rate-limited, pooled, test-safe audio facade over [FlameAudio].
///
/// Pre-allocates [AudioPool] instances during [preload] so rapid gameplay SFX
/// (shots, explosions, refueling) trigger with zero per-call player allocation
/// stutter on Android devices.
class SoundManager {
  SoundManager({
    bool enabled = true,
    bool testMode = false,
    DateTime Function()? clock,
  })  : _sfxEnabled = enabled,
        _testMode = testMode,
        _clock = clock ?? DateTime.now;

  static const String fire = 'fire.wav';
  static const String explosion = 'explosion.wav';
  static const String refuel = 'refuel.wav';
  static const String fuelLow = 'fuel_low.wav';
  static const String checkpoint = 'checkpoint.wav';
  static const String gameOver = 'game_over.wav';
  static const String uiClick = 'ui_click.wav';

  static const List<String> allAssets = <String>[
    fire,
    explosion,
    refuel,
    fuelLow,
    checkpoint,
    gameOver,
    uiClick,
  ];

  static const Map<String, int> _minIntervalMs = <String, int>{
    fire: 110,
    refuel: 260,
    fuelLow: 900,
    explosion: 70,
    uiClick: 40,
  };

  static const Map<String, ({int minPlayers, int maxPlayers})> _poolConfig =
      <String, ({int minPlayers, int maxPlayers})>{
    fire: (minPlayers: 1, maxPlayers: 3),
    explosion: (minPlayers: 1, maxPlayers: 3),
    refuel: (minPlayers: 1, maxPlayers: 2),
    fuelLow: (minPlayers: 1, maxPlayers: 1),
    checkpoint: (minPlayers: 1, maxPlayers: 1),
    uiClick: (minPlayers: 1, maxPlayers: 2),
    gameOver: (minPlayers: 1, maxPlayers: 1),
  };

  bool _sfxEnabled;
  final bool _testMode;
  final DateTime Function() _clock;
  bool _preloaded = false;
  final Map<String, int> _lastPlayedMs = <String, int>{};
  final Map<String, AudioPool> _pools = <String, AudioPool>{};

  bool get sfxEnabled => _sfxEnabled;

  set sfxEnabled(bool value) {
    _sfxEnabled = value;
  }

  bool get isPreloaded => _preloaded;

  /// Preloads all SFX assets and initializes low-latency [AudioPool]s.
  /// Silently ignores platform plugin errors in headless test environments.
  Future<void> preload() async {
    if (_testMode || _preloaded) return;
    try {
      await FlameAudio.audioCache.loadAll(allAssets);
      for (final asset in allAssets) {
        final cfg = _poolConfig[asset] ?? (minPlayers: 1, maxPlayers: 1);
        try {
          _pools[asset] = await FlameAudio.createPool(
            asset,
            minPlayers: cfg.minPlayers,
            maxPlayers: cfg.maxPlayers,
          );
        } catch (_) {
          // Leave asset unpooled; _playSafe falls back cleanly.
        }
      }
      _preloaded = true;
    } catch (_) {
      // Ignore audio plugin errors on unsupported/headless platforms.
    }
  }

  /// Plays [asset] if SFX are enabled and rate-limit cooldown has elapsed.
  /// Returns `true` if playback was dispatched (or accepted in test mode checks).
  bool play(String asset, {double volume = 1.0}) {
    if (!_sfxEnabled) return false;

    final nowMs = _clock().millisecondsSinceEpoch;
    final minInterval = _minIntervalMs[asset] ?? 0;
    final lastMs = _lastPlayedMs[asset];
    if (minInterval > 0 && lastMs != null && (nowMs - lastMs) < minInterval) {
      return false;
    }
    _lastPlayedMs[asset] = nowMs;

    if (_testMode) {
      return true;
    }

    unawaited(_playSafe(asset, volume.clamp(0.0, 1.0).toDouble()));
    return true;
  }

  Future<void> _playSafe(String asset, double volume) async {
    try {
      final pool = _pools[asset];
      if (pool != null) {
        await pool.start(volume: volume);
      } else {
        await FlameAudio.play(asset, volume: volume);
      }
    } catch (_) {
      // Ignore playback errors in tests or headless environments.
    }
  }

  void playFire() => play(fire, volume: 0.55);

  void playExplosion() => play(explosion, volume: 0.80);

  void playRefuel() => play(refuel, volume: 0.65);

  void playFuelLow() => play(fuelLow, volume: 0.70);

  void playCheckpoint() => play(checkpoint, volume: 0.80);

  void playGameOver() => play(gameOver, volume: 0.90);

  void playClick() => play(uiClick, volume: 0.55);
}

/// Shared [SoundManager] provider kept in sync with [playerSettingsProvider].
final soundManagerProvider = Provider<SoundManager>((ref) {
  final initialSettings = ref.read(playerSettingsProvider);
  final manager = SoundManager(enabled: initialSettings.sfxEnabled);
  ref.listen<PlayerSettings>(playerSettingsProvider, (_, next) {
    manager.sfxEnabled = next.sfxEnabled;
  });
  return manager;
});
