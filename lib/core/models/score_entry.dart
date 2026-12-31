import 'package:flutter/foundation.dart';

import 'country_catalog.dart';
import 'pilot_profile.dart';

/// Ranking scope supported by Tanga Retro Hub leaderboards.
enum LeaderboardScope {
  local,
  country,
  global;

  /// Canonical scope string sent to the Oracle Cloud REST API.
  String get apiValue {
    switch (this) {
      case LeaderboardScope.local:
        return 'local';
      case LeaderboardScope.country:
        return 'country';
      case LeaderboardScope.global:
        return 'global';
    }
  }
}

/// Immutable score record shared between local storage and cloud leaderboards.
@immutable
class ScoreEntry {
  const ScoreEntry({
    required this.gameId,
    required this.playerName,
    required this.score,
    required this.sector,
    required this.achievedAt,
    this.countryCode = 'TR',
    this.avatarId = kDefaultAvatarId,
    this.playerId,
    this.rank,
    this.synced = false,
  });

  final String gameId;
  final String playerName;
  final int score;
  final int sector;
  final DateTime achievedAt;
  final String countryCode;
  final String avatarId;
  final String? playerId;
  final int? rank;
  final bool synced;

  ScoreEntry copyWith({
    String? gameId,
    String? playerName,
    int? score,
    int? sector,
    DateTime? achievedAt,
    String? countryCode,
    String? avatarId,
    String? playerId,
    int? rank,
    bool? synced,
  }) {
    return ScoreEntry(
      gameId: gameId ?? this.gameId,
      playerName: playerName ?? this.playerName,
      score: score ?? this.score,
      sector: sector ?? this.sector,
      achievedAt: achievedAt ?? this.achievedAt,
      countryCode: countryCode != null
          ? normalizeCountryCode(countryCode)
          : this.countryCode,
      avatarId: avatarId != null ? avatarById(avatarId).id : this.avatarId,
      playerId: playerId ?? this.playerId,
      rank: rank ?? this.rank,
      synced: synced ?? this.synced,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'gameId': gameId,
      'playerName': playerName,
      'score': score,
      'sector': sector,
      'achievedAt': achievedAt.toUtc().toIso8601String(),
      'countryCode': normalizeCountryCode(countryCode),
      'avatarId': avatarById(avatarId).id,
      'synced': synced,
    };
    if (playerId != null && playerId!.isNotEmpty) {
      map['playerId'] = playerId;
    }
    if (rank != null) {
      map['rank'] = rank;
    }
    return map;
  }

  factory ScoreEntry.fromJson(Map<String, dynamic> json) {
    final rawScore = json['score'];
    final rawSector = json['sector'];
    final rawDate = json['achievedAt'];
    final rawCountry = json['countryCode'] as String?;
    final rawAvatar = json['avatarId'] as String?;
    final rawPlayerId = json['playerId'] as String?;
    final rawRank = json['rank'];

    DateTime parsedDate;
    if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate)?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    } else if (rawDate is int) {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(rawDate, isUtc: true);
    } else {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }

    return ScoreEntry(
      gameId: (json['gameId'] as String?) ?? 'canyon_wing',
      playerName: (json['playerName'] as String?)?.trim().isNotEmpty == true
          ? (json['playerName'] as String).trim()
          : 'PILOT',
      score: rawScore is num ? rawScore.toInt() : 0,
      sector: rawSector is num ? rawSector.toInt() : 1,
      achievedAt: parsedDate,
      countryCode: normalizeCountryCode(rawCountry),
      avatarId: avatarById(rawAvatar).id,
      playerId: (rawPlayerId != null && rawPlayerId.trim().isNotEmpty)
          ? rawPlayerId.trim()
          : null,
      rank: rawRank is num ? rawRank.toInt() : null,
      synced: json['synced'] == true,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScoreEntry &&
        other.gameId == gameId &&
        other.playerName == playerName &&
        other.score == score &&
        other.sector == sector &&
        other.achievedAt.toUtc() == achievedAt.toUtc() &&
        other.countryCode == countryCode &&
        other.avatarId == avatarId &&
        other.playerId == playerId &&
        other.rank == rank &&
        other.synced == synced;
  }

  @override
  int get hashCode => Object.hash(
        gameId,
        playerName,
        score,
        sector,
        achievedAt.toUtc(),
        countryCode,
        avatarId,
        playerId,
        rank,
        synced,
      );

  @override
  String toString() {
    return 'ScoreEntry(gameId: $gameId, playerName: $playerName, '
        'score: $score, sector: $sector, countryCode: $countryCode, '
        'avatarId: $avatarId, playerId: $playerId, rank: $rank, '
        'achievedAt: ${achievedAt.toUtc().toIso8601String()}, '
        'synced: $synced)';
  }
}

/// Immutable leaderboard response page covering local, country, and global
/// rankings.
@immutable
class LeaderboardPage {
  const LeaderboardPage({
    required this.gameId,
    required this.scope,
    this.countryCode,
    required this.entries,
    this.playerEntry,
    this.totalPlayers = 0,
    this.isOfflineFallback = false,
    required this.fetchedAt,
  });

  final String gameId;
  final LeaderboardScope scope;
  final String? countryCode;
  final List<ScoreEntry> entries;
  final ScoreEntry? playerEntry;
  final int totalPlayers;
  final bool isOfflineFallback;
  final DateTime fetchedAt;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LeaderboardPage &&
        other.gameId == gameId &&
        other.scope == scope &&
        other.countryCode == countryCode &&
        listEquals(other.entries, entries) &&
        other.playerEntry == playerEntry &&
        other.totalPlayers == totalPlayers &&
        other.isOfflineFallback == isOfflineFallback &&
        other.fetchedAt.toUtc() == fetchedAt.toUtc();
  }

  @override
  int get hashCode => Object.hash(
        gameId,
        scope,
        countryCode,
        Object.hashAll(entries),
        playerEntry,
        totalPlayers,
        isOfflineFallback,
        fetchedAt.toUtc(),
      );
}
