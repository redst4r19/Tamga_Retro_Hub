import 'package:flutter/material.dart';

/// Immutable pilot rank tier unlocked automatically by reaching sectors.
@immutable
class PilotRank {
  const PilotRank({
    required this.id,
    required this.titleTr,
    required this.minSector,
    required this.accentColor,
    required this.tier,
  });

  final String id;
  final String titleTr;
  final int minSector;
  final Color accentColor;
  final int tier;
}

/// Ordered progression of 10 pilot ranks from Sector 1 to Sector 150.
const List<PilotRank> kPilotRanks = <PilotRank>[
  PilotRank(
    id: 'cadet',
    titleTr: 'Aday Pilot',
    minSector: 1,
    accentColor: Color(0xFF94A3B8),
    tier: 1,
  ),
  PilotRank(
    id: 'scout',
    titleTr: 'Keşif Pilotu',
    minSector: 3,
    accentColor: Color(0xFF38BDF8),
    tier: 2,
  ),
  PilotRank(
    id: 'lieutenant',
    titleTr: 'Teğmen',
    minSector: 6,
    accentColor: Color(0xFF22D3EE),
    tier: 3,
  ),
  PilotRank(
    id: 'captain',
    titleTr: 'Yüzbaşı',
    minSector: 10,
    accentColor: Color(0xFF34D399),
    tier: 4,
  ),
  PilotRank(
    id: 'major',
    titleTr: 'Binbaşı',
    minSector: 18,
    accentColor: Color(0xFFA3E635),
    tier: 5,
  ),
  PilotRank(
    id: 'lt_colonel',
    titleTr: 'Yarbay',
    minSector: 30,
    accentColor: Color(0xFFFACC15),
    tier: 6,
  ),
  PilotRank(
    id: 'colonel',
    titleTr: 'Albay',
    minSector: 50,
    accentColor: Color(0xFFF59E0B),
    tier: 7,
  ),
  PilotRank(
    id: 'brigadier',
    titleTr: 'Tuğgeneral',
    minSector: 75,
    accentColor: Color(0xFFFB923C),
    tier: 8,
  ),
  PilotRank(
    id: 'marshal',
    titleTr: 'Kanyon Mareşali',
    minSector: 100,
    accentColor: Color(0xFFF43F5E),
    tier: 9,
  ),
  PilotRank(
    id: 'legend',
    titleTr: 'Efsanevi As',
    minSector: 150,
    accentColor: Color(0xFFE879F9),
    tier: 10,
  ),
];

/// Returns the highest [PilotRank] earned for [sector].
PilotRank rankForSector(int sector) {
  final safeSector = sector < 1 ? 1 : sector;
  var earned = kPilotRanks.first;
  for (final rank in kPilotRanks) {
    if (safeSector >= rank.minSector) {
      earned = rank;
    } else {
      break;
    }
  }
  return earned;
}

/// Returns the next [PilotRank] above [sector], or `null` at max rank.
PilotRank? nextRankForSector(int sector) {
  final safeSector = sector < 1 ? 1 : sector;
  for (final rank in kPilotRanks) {
    if (rank.minSector > safeSector) {
      return rank;
    }
  }
  return null;
}

/// Returns normalized `[0.0..1.0]` progress toward the next rank tier.
double rankProgressForSector(int sector) {
  final current = rankForSector(sector);
  final next = nextRankForSector(sector);
  if (next == null) return 1.0;
  final span = next.minSector - current.minSector;
  if (span <= 0) return 1.0;
  final progressed = (sector < current.minSector ? current.minSector : sector) -
      current.minSector;
  return (progressed / span).clamp(0.0, 1.0).toDouble();
}

/// Immutable specification for a retro pixel-art pilot helmet avatar.
@immutable
class PilotAvatarSpec {
  const PilotAvatarSpec({
    required this.id,
    required this.nameTr,
    required this.minSector,
    required this.primaryColor,
    required this.visorColor,
    required this.accentColor,
  });

  final String id;
  final String nameTr;
  final int minSector;
  final Color primaryColor;
  final Color visorColor;
  final Color accentColor;
}

/// Default avatar ID assigned to new pilots.
const String kDefaultAvatarId = 'falcon';

/// 8 retro pilot avatars (4 starter + 4 prestige unlockables).
const List<PilotAvatarSpec> kPilotAvatars = <PilotAvatarSpec>[
  PilotAvatarSpec(
    id: 'falcon',
    nameTr: 'Şahin Pilot',
    minSector: 1,
    primaryColor: Color(0xFFF8FAFC),
    visorColor: Color(0xFF0EA5E9),
    accentColor: Color(0xFFF59E0B),
  ),
  PilotAvatarSpec(
    id: 'viper',
    nameTr: 'Kızıl Engerek',
    minSector: 1,
    primaryColor: Color(0xFFDC2626),
    visorColor: Color(0xFFFACC15),
    accentColor: Color(0xFFF8FAFC),
  ),
  PilotAvatarSpec(
    id: 'cobalt',
    nameTr: 'Kobalt Avcı',
    minSector: 1,
    primaryColor: Color(0xFF2563EB),
    visorColor: Color(0xFF67E8F9),
    accentColor: Color(0xFFE2E8F0),
  ),
  PilotAvatarSpec(
    id: 'cyber',
    nameTr: 'Siber Gözcü',
    minSector: 1,
    primaryColor: Color(0xFF0F766E),
    visorColor: Color(0xFF34D399),
    accentColor: Color(0xFF22D3EE),
  ),
  PilotAvatarSpec(
    id: 'captain',
    nameTr: 'Kaptan Kartal',
    minSector: 10,
    primaryColor: Color(0xFF065F46),
    visorColor: Color(0xFFFACC15),
    accentColor: Color(0xFF34D399),
  ),
  PilotAvatarSpec(
    id: 'phantom',
    nameTr: 'Hayalet Maske',
    minSector: 25,
    primaryColor: Color(0xFF1E293B),
    visorColor: Color(0xFF22D3EE),
    accentColor: Color(0xFF94A3B8),
  ),
  PilotAvatarSpec(
    id: 'commander',
    nameTr: 'Kanyon Komutanı',
    minSector: 50,
    primaryColor: Color(0xFF9A3412),
    visorColor: Color(0xFFFDE047),
    accentColor: Color(0xFFF59E0B),
  ),
  PilotAvatarSpec(
    id: 'marshal',
    nameTr: 'Altın Mareşal',
    minSector: 100,
    primaryColor: Color(0xFFFACC15),
    visorColor: Color(0xFFF43F5E),
    accentColor: Color(0xFFFFFFFF),
  ),
];

/// Resolves an avatar spec by [id], falling back safely to [kDefaultAvatarId].
PilotAvatarSpec avatarById(String? id) {
  final normalized = id?.trim().toLowerCase() ?? '';
  for (final spec in kPilotAvatars) {
    if (spec.id == normalized) {
      return spec;
    }
  }
  return kPilotAvatars.first;
}

/// Returns `true` when [bestSector] unlocks [avatar].
bool isAvatarUnlocked(PilotAvatarSpec avatar, int bestSector) {
  return bestSector >= avatar.minSector;
}
