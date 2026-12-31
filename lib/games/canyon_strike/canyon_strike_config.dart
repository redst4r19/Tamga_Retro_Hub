/// Core constants, enums, and immutable HUD state for Canyon Wing (Vadi Akıncısı).
///
/// Pure Dart file with zero Flutter/Flame UI imports so level generation and
/// unit tests can import it anywhere without engine bindings.

/// Virtual camera/world resolution (9:16 retro portrait).
const double kWorldWidth = 360.0;
const double kWorldHeight = 640.0;

/// Vertical height of a single procedural canyon terrain slice in world units.
const double kSliceHeight = 32.0;

/// Forward scrolling speed tiers (world units / second) — calm retro opening
/// that accelerates gently through mid-game and sharply at high sectors.
const double kSpeedSlow = 62.0;
const double kSpeedCruise = 96.0;
const double kSpeedBoost = 148.0;
const double kSectorSpeedBonus = 8.0;
const double kMaxSectorSpeedBonus = 155.0;

/// Fuel system tuning (balanced for calmer opening speed).
const double kMaxFuel = 100.0;
const double kFuelDrainSlow = 2.6;
const double kFuelDrainCruise = 3.8;
const double kFuelDrainBoost = 5.6;
const double kFuelRefillRate = 38.0;
const double kLowFuelThreshold = 25.0;

/// Scoring & lives tuning.
const int kScoreBoat = 60;
const int kScoreChopper = 90;
const int kScoreStriker = 150;
const int kScoreFuelDestroy = 120;
const int kScoreBridgeBase = 500;
const int kScoreBridgeSectorBonus = 100;
const int kExtraLifeInterval = 10000;
const int kStartingLives = 3;
const int kMaxLives = 5;

/// World distance between checkpoint bridges.
const double kSectorLength = 3200.0;

/// Canyon geometry safety invariants.
const double kMinChannelWidth = 110.0;
const double kMinIslandChannelWidth = 210.0;
const double kMinIslandSideClearance = 68.0;
const double kOpeningSafeZoneHeight = 420.0;
const double kEnemySafeZoneHeight = 360.0;

/// Player & projectile constants.
const double kPlayerWidth = 48.0;
const double kPlayerHeight = 50.0;
const double kPlayerFixedY = 498.0;
const double kPlayerKeyboardSpeed = 235.0;
const double kPlayerFireCooldown = 0.16;
const double kBoltRelativeSpeed = 540.0;
const double kRespawnInvulnerabilitySeconds = 2.2;

/// Nonlinear forward speed bonus added per sector (1-based).
///
/// - Sectors 1..4: gentle ramp (+8/sector -> 0, 8, 16, 24)
/// - Sectors 5..7: noticeable mid-game climb (+14/sector -> 38, 52, 66)
/// - Sectors 8+: serious high-level rush (+22/sector -> 88, 110, 132, 155 cap)
double speedBonusForSector(int sector) {
  final s = sector < 1 ? 1 : sector;
  var bonus = 0.0;
  for (var level = 2; level <= s; level++) {
    if (level <= 4) {
      bonus += 8.0;
    } else if (level <= 7) {
      bonus += 14.0;
    } else {
      bonus += 22.0;
    }
  }
  return bonus.clamp(0.0, kMaxSectorSpeedBonus).toDouble();
}

/// Throttle modes controlling forward scroll speed and fuel consumption.
enum SpeedMode {
  slow,
  cruise,
  boost,
}

/// Convenience tuning helpers on [SpeedMode].
extension SpeedModeTuning on SpeedMode {
  double get baseSpeed {
    switch (this) {
      case SpeedMode.slow:
        return kSpeedSlow;
      case SpeedMode.cruise:
        return kSpeedCruise;
      case SpeedMode.boost:
        return kSpeedBoost;
    }
  }

  /// Forward scroll speed scaled nonlinearly by current [sector] (1-based).
  double speedForSector(int sector) {
    return baseSpeed + speedBonusForSector(sector);
  }

  double get fuelDrainPerSecond {
    switch (this) {
      case SpeedMode.slow:
        return kFuelDrainSlow;
      case SpeedMode.cruise:
        return kFuelDrainCruise;
      case SpeedMode.boost:
        return kFuelDrainBoost;
    }
  }

  /// Fixed vertical player anchor inside the 640px virtual viewport so the jet
  /// never drifts upward or exits the screen.
  double get playerViewportY => kPlayerFixedY;

  String get label {
    switch (this) {
      case SpeedMode.slow:
        return 'YAVAŞ';
      case SpeedMode.cruise:
        return 'SEYİR';
      case SpeedMode.boost:
        return 'TURBO';
    }
  }
}

/// High-level gameplay lifecycle phase.
enum GamePhase {
  playing,
  paused,
  gameOver,
}

/// Immutable snapshot consumed by the Flutter HUD & overlay layer.
class CanyonHudState {
  const CanyonHudState({
    required this.phase,
    required this.score,
    required this.highScore,
    required this.fuel,
    required this.lives,
    required this.sector,
    required this.speedMode,
    required this.isRefueling,
    required this.isFuelLow,
    required this.autoFire,
    required this.sfxEnabled,
    required this.isNewHighScore,
  });

  factory CanyonHudState.initial({
    int highScore = 0,
    bool autoFire = true,
    bool sfxEnabled = true,
  }) {
    return CanyonHudState(
      phase: GamePhase.playing,
      score: 0,
      highScore: highScore,
      fuel: kMaxFuel,
      lives: kStartingLives,
      sector: 1,
      speedMode: SpeedMode.cruise,
      isRefueling: false,
      isFuelLow: false,
      autoFire: autoFire,
      sfxEnabled: sfxEnabled,
      isNewHighScore: false,
    );
  }

  final GamePhase phase;
  final int score;
  final int highScore;
  final double fuel;
  final int lives;
  final int sector;
  final SpeedMode speedMode;
  final bool isRefueling;
  final bool isFuelLow;
  final bool autoFire;
  final bool sfxEnabled;
  final bool isNewHighScore;

  CanyonHudState copyWith({
    GamePhase? phase,
    int? score,
    int? highScore,
    double? fuel,
    int? lives,
    int? sector,
    SpeedMode? speedMode,
    bool? isRefueling,
    bool? isFuelLow,
    bool? autoFire,
    bool? sfxEnabled,
    bool? isNewHighScore,
  }) {
    return CanyonHudState(
      phase: phase ?? this.phase,
      score: score ?? this.score,
      highScore: highScore ?? this.highScore,
      fuel: fuel ?? this.fuel,
      lives: lives ?? this.lives,
      sector: sector ?? this.sector,
      speedMode: speedMode ?? this.speedMode,
      isRefueling: isRefueling ?? this.isRefueling,
      isFuelLow: isFuelLow ?? this.isFuelLow,
      autoFire: autoFire ?? this.autoFire,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      isNewHighScore: isNewHighScore ?? this.isNewHighScore,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CanyonHudState &&
        other.phase == phase &&
        other.score == score &&
        other.highScore == highScore &&
        (other.fuel - fuel).abs() < 0.01 &&
        other.lives == lives &&
        other.sector == sector &&
        other.speedMode == speedMode &&
        other.isRefueling == isRefueling &&
        other.isFuelLow == isFuelLow &&
        other.autoFire == autoFire &&
        other.sfxEnabled == sfxEnabled &&
        other.isNewHighScore == isNewHighScore;
  }

  @override
  int get hashCode => Object.hash(
        phase,
        score,
        highScore,
        (fuel * 10).round(),
        lives,
        sector,
        speedMode,
        isRefueling,
        isFuelLow,
        autoFire,
        sfxEnabled,
        isNewHighScore,
      );
}
