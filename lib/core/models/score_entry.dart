import 'package:flutter/foundation.dart';

/// Immutable score record shared between local storage and cloud leaderboards.
@immutable
class ScoreEntry {
  const ScoreEntry({
    required this.gameId,
    required this.playerName,
    required this.score,
    required this.sector,
    required this.achievedAt,
    this.synced = false,
  });

  final String gameId;
  final String playerName;
  final int score;
  final int sector;
  final DateTime achievedAt;
  final bool synced;

  ScoreEntry copyWith({
    String? gameId,
    String? playerName,
    int? score,
    int? sector,
    DateTime? achievedAt,
    bool? synced,
  }) {
    return ScoreEntry(
      gameId: gameId ?? this.gameId,
      playerName: playerName ?? this.playerName,
      score: score ?? this.score,
      sector: sector ?? this.sector,
      achievedAt: achievedAt ?? this.achievedAt,
      synced: synced ?? this.synced,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'gameId': gameId,
      'playerName': playerName,
      'score': score,
      'sector': sector,
      'achievedAt': achievedAt.toUtc().toIso8601String(),
      'synced': synced,
    };
  }

  factory ScoreEntry.fromJson(Map<String, dynamic> json) {
    final rawScore = json['score'];
    final rawSector = json['sector'];
    final rawDate = json['achievedAt'];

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
        other.synced == synced;
  }

  @override
  int get hashCode => Object.hash(
        gameId,
        playerName,
        score,
        sector,
        achievedAt.toUtc(),
        synced,
      );

  @override
  String toString() {
    return 'ScoreEntry(gameId: $gameId, playerName: $playerName, '
        'score: $score, sector: $sector, achievedAt: ${achievedAt.toUtc().toIso8601String()}, '
        'synced: $synced)';
  }
}
