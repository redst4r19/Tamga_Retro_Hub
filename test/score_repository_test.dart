import 'package:canyon_strike/core/models/country_catalog.dart';
import 'package:canyon_strike/core/models/score_entry.dart';
import 'package:canyon_strike/core/storage/local_score_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const gameId = 'canyon_strike';

  late LocalScoreRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = LocalScoreRepository();
  });

  group('LocalScoreRepository', () {
    test('loadHighScore returns 0 when no scores exist', () async {
      expect(await repository.loadHighScore(gameId), equals(0));
      expect(await repository.loadScores(gameId), isEmpty);
    });

    test('saveScore keeps top 10 entries sorted highest first', () async {
      final baseTime = DateTime.utc(2026, 12, 1, 12, 0);
      final rawScores = <int>[
        120, 950, 400, 1500, 2200, 780, 3100, 650, 50, 1800, 2700, 1100,
      ];

      for (var i = 0; i < rawScores.length; i++) {
        await repository.saveScore(
          ScoreEntry(
            gameId: gameId,
            playerName: 'PILOT_$i',
            score: rawScores[i],
            sector: (i % 4) + 1,
            achievedAt: baseTime.add(Duration(minutes: i)),
            countryCode: i.isEven ? 'TR' : 'DE',
          ),
        );
      }

      final stored = await repository.loadScores(gameId);
      expect(stored.length, equals(LocalScoreRepository.maxEntriesPerGame));
      expect(stored.length, equals(10));

      final expectedTop10 = List<int>.from(rawScores)
        ..sort((a, b) => b.compareTo(a));
      expect(
        stored.map((entry) => entry.score).toList(),
        equals(expectedTop10.take(10).toList()),
      );
      expect(await repository.loadHighScore(gameId), equals(3100));
    });

    test('saveScore returns true only when strictly higher than previous high score', () async {
      final t0 = DateTime.utc(2026, 12, 2, 10, 0);

      final first = await repository.saveScore(
        ScoreEntry(
          gameId: gameId,
          playerName: 'ACE',
          score: 1000,
          sector: 1,
          achievedAt: t0,
        ),
      );
      expect(first, isTrue);

      final lower = await repository.saveScore(
        ScoreEntry(
          gameId: gameId,
          playerName: 'ACE',
          score: 800,
          sector: 1,
          achievedAt: t0.add(const Duration(minutes: 1)),
        ),
      );
      expect(lower, isFalse);

      final equal = await repository.saveScore(
        ScoreEntry(
          gameId: gameId,
          playerName: 'ACE',
          score: 1000,
          sector: 1,
          achievedAt: t0.add(const Duration(minutes: 2)),
        ),
      );
      expect(equal, isFalse);

      final higher = await repository.saveScore(
        ScoreEntry(
          gameId: gameId,
          playerName: 'ACE',
          score: 1001,
          sector: 2,
          achievedAt: t0.add(const Duration(minutes: 3)),
        ),
      );
      expect(higher, isTrue);
      expect(await repository.loadHighScore(gameId), equals(1001));
    });

    test('getOrCreatePlayerId generates and persists stable hex ID', () async {
      final firstId = await repository.getOrCreatePlayerId();
      final secondId = await repository.getOrCreatePlayerId();

      expect(firstId, isNotEmpty);
      expect(firstId.length, equals(32));
      expect(secondId, equals(firstId));
    });

    test('loadUnsyncedScores and markScoreSynced track sync state', () async {
      final entryA = ScoreEntry(
        gameId: gameId,
        playerName: 'FALCON',
        score: 4200,
        sector: 3,
        achievedAt: DateTime.utc(2026, 12, 4, 8, 0),
        countryCode: 'TR',
        playerId: 'player-a',
        synced: false,
      );
      final entryB = ScoreEntry(
        gameId: gameId,
        playerName: 'EAGLE',
        score: 3800,
        sector: 2,
        achievedAt: DateTime.utc(2026, 12, 4, 9, 0),
        countryCode: 'de',
        playerId: 'player-b',
        synced: false,
      );

      await repository.saveScore(entryA);
      await repository.saveScore(entryB);

      final unsyncedBefore = await repository.loadUnsyncedScores(gameId);
      expect(unsyncedBefore.length, equals(2));
      expect(unsyncedBefore.last.countryCode, equals('DE'));

      await repository.markScoreSynced(entryA);

      final unsyncedAfter = await repository.loadUnsyncedScores(gameId);
      expect(unsyncedAfter.length, equals(1));
      expect(unsyncedAfter.single.playerName, equals('EAGLE'));
      expect(unsyncedAfter.single.synced, isFalse);

      final all = await repository.loadScores(gameId);
      expect(all.first.playerName, equals('FALCON'));
      expect(all.first.synced, isTrue);
    });

    test('clearScores removes all persisted entries for a game', () async {
      await repository.saveScore(
        ScoreEntry(
          gameId: gameId,
          playerName: 'PILOT',
          score: 2500,
          sector: 2,
          achievedAt: DateTime.utc(2026, 12, 3, 9, 0),
        ),
      );
      expect(await repository.loadScores(gameId), isNotEmpty);

      await repository.clearScores(gameId);
      expect(await repository.loadScores(gameId), isEmpty);
      expect(await repository.loadHighScore(gameId), equals(0));
    });

    test('PlayerSettings save and load round-trip preserves country, callsign, avatar, and bestSector', () async {
      final defaults = await repository.loadSettings();
      expect(defaults.sfxEnabled, isTrue);
      expect(defaults.autoFire, isTrue);
      expect(defaults.dragSensitivity, equals(1.2));
      expect(
        defaults.countryCode,
        equals(detectDeviceCountryCode(fallback: 'TR')),
      );
      expect(defaults.playerCallsign, equals('ACE'));
      expect(defaults.avatarId, equals('falcon'));
      expect(defaults.bestSector, equals(1));

      const custom = PlayerSettings(
        sfxEnabled: false,
        autoFire: false,
        dragSensitivity: 1.65,
        countryCode: 'DE',
        playerCallsign: 'KARTAL',
        avatarId: 'captain',
        bestSector: 14,
      );
      await repository.saveSettings(custom);

      final loaded = await repository.loadSettings();
      expect(loaded, equals(custom));
    });
  });
}
