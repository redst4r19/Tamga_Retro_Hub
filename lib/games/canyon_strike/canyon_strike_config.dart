/// Core constants, enums, and immutable HUD state for Canyon Wing (Vadi Akıncısı).
///
/// Pure Dart file with zero Flutter/Flame UI imports so level generation and
/// unit tests can import it anywhere without engine bindings.

/// Virtual camera/world resolution (9:16 retro portrait).
const double kWorldWidth = 360.0;
const double kWorldHeight = 640.0;

/// Vertical height of a single procedural canyon terrain slice in world units.
const double kSliceHeight = 32.0;

/// Automatic forward scrolling speed curve (world units / second).
/// Starts calm and ramps gently as the player clears sectors.
const double kBaseScrollSpeed = 92.0;
const double kMaxScrollSpeed = 265.0;

/// Rate-limited horizontal handling curve (world units / second).
/// Starts calm & weighty, climbs gently with sector, and jumps with rare
/// collectible speed/agility packages.
const double kBaseLateralSpeed = 135.0;
const double kLateralSectorStep = 2.5;
const double kMaxLateralSectorBonus = 95.0;
const double kAgilityPackageBonus = 22.0;
const int kMaxAgilityPackages = 5;
const double kMaxLateralSpeed = 320.0;

/// Fuel system tuning (balanced for automatic progressive speed).
const double kMaxFuel = 100.0;
const double kFuelDrainPerSecond = 3.6;
const double kFuelRefillRate = 38.0;
const double kLowFuelThreshold = 25.0;

/// Scoring & lives tuning.
const int kScoreBoat = 60;
const int kScoreChopper = 90;
const int kScoreStriker = 150;
const int kScoreFuelDestroy = 120;
const int kScoreSpeedPackage = 250;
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

/// Player & weapon constants.
const double kPlayerWidth = 48.0;
const double kPlayerHeight = 50.0;
const double kPlayerFixedY = 545.0;
const double kPlayerFireCooldown = 0.24;
const double kBoltRelativeSpeed = 300.0;
const double kRespawnInvulnerabilitySeconds = 2.2;

/// Maximum number of active player bullets allowed on screen simultaneously.
///
/// Strict screen-capped rule:
/// - Sectors 1..49: **1** bullet (next shot waits until current exits/hits)
/// - Sectors 50..99: **2** bullets
/// - Sectors 100+: **3** bullets (hard maximum cap)
int bulletCountForSector(int sector) {
  final s = sector < 1 ? 1 : sector;
  if (s >= 100) return 3;
  if (s >= 50) return 2;
  return 1;
}

/// Gentle automatic forward scroll speed scaled by [sector] (1-based).
///
/// - Sectors 1..5: +5.0 per sector (`92 -> 112`)
/// - Sectors 6..15: +7.0 per sector (`119 -> 182`)
/// - Sectors 16+: +9.0 per sector capped at [kMaxScrollSpeed] (`265.0`)
double scrollSpeedForSector(int sector) {
  final s = sector < 1 ? 1 : sector;
  var speed = kBaseScrollSpeed;
  for (var level = 2; level <= s; level++) {
    if (level <= 5) {
      speed += 5.0;
    } else if (level <= 15) {
      speed += 7.0;
    } else {
      speed += 9.0;
    }
    if (speed >= kMaxScrollSpeed) {
      return kMaxScrollSpeed;
    }
  }
  return speed;
}

/// Maximum horizontal steering speed allowed at [sector] and [agilityPackages].
double lateralSpeedForSector(int sector, {int agilityPackages = 0}) {
  final safeSector = sector < 1 ? 1 : sector;
  final clampedPackages = agilityPackages < 0
      ? 0
      : (agilityPackages > kMaxAgilityPackages
          ? kMaxAgilityPackages
          : agilityPackages);
  final rawSectorBonus = (safeSector - 1) * kLateralSectorStep;
  final sectorBonus = rawSectorBonus > kMaxLateralSectorBonus
      ? kMaxLateralSectorBonus
      : rawSectorBonus;
  final total = kBaseLateralSpeed +
      sectorBonus +
      (clampedPackages * kAgilityPackageBonus);
  return total > kMaxLateralSpeed ? kMaxLateralSpeed : total;
}

/// High-level gameplay lifecycle phase.
enum GamePhase {
  playing,
  paused,
  gameOver,
}

/// Immutable snapshot consumed by the Flutter HUD & overlay layer.
///
/// Fuel equality is quantized to 2% steps so the Flutter HUD rebuilds only a
/// couple of times per second instead of every game frame.
class CanyonHudState {
  const CanyonHudState({
    required this.phase,
    required this.score,
    required this.highScore,
    required this.fuel,
    required this.lives,
    required this.sector,
    required this.bulletCount,
    this.agilityLevel = 0,
    required this.isRefueling,
    required this.isFuelLow,
    required this.sfxEnabled,
    required this.isNewHighScore,
  });

  factory CanyonHudState.initial({
    int highScore = 0,
    bool sfxEnabled = true,
    int sector = 1,
  }) {
    return CanyonHudState(
      phase: GamePhase.playing,
      score: 0,
      highScore: highScore,
      fuel: kMaxFuel,
      lives: kStartingLives,
      sector: sector,
      bulletCount: bulletCountForSector(sector),
      agilityLevel: 0,
      isRefueling: false,
      isFuelLow: false,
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
  final int bulletCount;
  final int agilityLevel;
  final bool isRefueling;
  final bool isFuelLow;
  final bool sfxEnabled;
  final bool isNewHighScore;

  CanyonHudState copyWith({
    GamePhase? phase,
    int? score,
    int? highScore,
    double? fuel,
    int? lives,
    int? sector,
    int? bulletCount,
    int? agilityLevel,
    bool? isRefueling,
    bool? isFuelLow,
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
      bulletCount: bulletCount ?? this.bulletCount,
      agilityLevel: agilityLevel ?? this.agilityLevel,
      isRefueling: isRefueling ?? this.isRefueling,
      isFuelLow: isFuelLow ?? this.isFuelLow,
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
        (other.fuel / 2.0).round() == (fuel / 2.0).round() &&
        other.lives == lives &&
        other.sector == sector &&
        other.bulletCount == bulletCount &&
        other.agilityLevel == agilityLevel &&
        other.isRefueling == isRefueling &&
        other.isFuelLow == isFuelLow &&
        other.sfxEnabled == sfxEnabled &&
        other.isNewHighScore == isNewHighScore;
  }

  @override
  int get hashCode => Object.hash(
        phase,
        score,
        highScore,
        (fuel / 2.0).round(),
        lives,
        sector,
        bulletCount,
        agilityLevel,
        isRefueling,
        isFuelLow,
        sfxEnabled,
        isNewHighScore,
      );
}
