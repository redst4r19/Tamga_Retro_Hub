import 'dart:convert';

import 'package:canyon_strike/core/models/score_entry.dart';
import 'package:canyon_strike/core/network/leaderboard_api.dart';
import 'package:canyon_strike/core/storage/local_score_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const gameId = 'canyon_strike';
  const secret = 'oracle-test-secret';
  const jwt = 'test.jwt.token';
  final baseUrl = Uri.parse('https://api.tangaplay.example');

  late LocalScoreRepository localRepository;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    localRepository = LocalScoreRepository();
  });

  group('OracleCloudLeaderboardClient', () {
    test('fetchLeaderboard global sends scope=global and signed headers', () async {
      late http.Request capturedRequest;

      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'scores': <Map<String, dynamic>>[
              <String, dynamic>{
                'gameId': gameId,
                'playerId': 'p-1',
                'playerName': 'NOVA',
                'countryCode': 'JP',
                'score': 18500,
                'sector': 5,
                'rank': 1,
                'achievedAt': '2026-12-30T20:00:00.000Z',
              },
              <String, dynamic>{
                'gameId': gameId,
                'playerId': 'p-2',
                'playerName': 'ACE',
                'countryCode': 'TR',
                'score': 15200,
                'sector': 4,
                'achievedAt': '2026-12-30T20:05:00.000Z',
              },
            ],
            'playerEntry': <String, dynamic>{
              'gameId': gameId,
              'playerId': 'p-2',
              'playerName': 'ACE',
              'countryCode': 'TR',
              'score': 15200,
              'sector': 4,
              'rank': 2,
              'achievedAt': '2026-12-30T20:05:00.000Z',
            },
            'totalPlayers': 420,
          }),
          200,
        );
      });

      final client = OracleCloudLeaderboardClient(
        baseUrl: baseUrl,
        signer: HmacRequestSigner(hmacSecret: secret, jwtToken: jwt),
        localRepository: localRepository,
        httpClient: mockClient,
      );

      final page = await client.fetchLeaderboard(
        gameId,
        scope: LeaderboardScope.global,
        limit: 25,
        playerId: 'p-2',
      );

      expect(capturedRequest.url.path, equals('/v1/games/$gameId/leaderboard'));
      expect(capturedRequest.url.queryParameters['scope'], equals('global'));
      expect(capturedRequest.url.queryParameters['limit'], equals('25'));
      expect(capturedRequest.url.queryParameters['playerId'], equals('p-2'));
      expect(
        capturedRequest.url.queryParameters.containsKey('country'),
        isFalse,
      );
      expect(capturedRequest.headers['Authorization'], equals('Bearer $jwt'));
      expect(capturedRequest.headers['X-Tamga-Signature'], isNotNull);

      expect(page.scope, equals(LeaderboardScope.global));
      expect(page.isOfflineFallback, isFalse);
      expect(page.totalPlayers, equals(420));
      expect(page.entries.length, equals(2));
      expect(page.entries[0].countryCode, equals('JP'));
      expect(page.entries[0].rank, equals(1));
      expect(page.entries[1].rank, equals(2));
      expect(page.playerEntry?.playerName, equals('ACE'));
      expect(page.playerEntry?.rank, equals(2));
    });

    test('fetchLeaderboard country sends scope=country and country=TR', () async {
      late http.Request capturedRequest;

      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'scores': <Map<String, dynamic>>[
              <String, dynamic>{
                'gameId': gameId,
                'playerId': 'tr-1',
                'playerName': 'ATMACA',
                'countryCode': 'TR',
                'score': 12300,
                'sector': 4,
                'achievedAt': '2026-12-30T21:00:00.000Z',
              },
            ],
            'totalPlayers': 88,
          }),
          200,
        );
      });

      final client = OracleCloudLeaderboardClient(
        baseUrl: baseUrl,
        signer: HmacRequestSigner(hmacSecret: secret),
        httpClient: mockClient,
      );

      final page = await client.fetchLeaderboard(
        gameId,
        scope: LeaderboardScope.country,
        countryCode: 'tr',
      );

      expect(capturedRequest.url.queryParameters['scope'], equals('country'));
      expect(capturedRequest.url.queryParameters['country'], equals('TR'));
      expect(page.scope, equals(LeaderboardScope.country));
      expect(page.countryCode, equals('TR'));
      expect(page.totalPlayers, equals(88));
      expect(page.entries.single.playerName, equals('ATMACA'));
      expect(page.entries.single.synced, isTrue);
    });

    test('submitScore sends countryCode and playerId and returns synced=true', () async {
      late Map<String, dynamic> sentBody;

      final mockClient = MockClient((request) async {
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(<String, dynamic>{
            ...sentBody,
            'rank': 7,
          }),
          201,
        );
      });

      final client = OracleCloudLeaderboardClient(
        baseUrl: baseUrl,
        signer: HmacRequestSigner(hmacSecret: secret, jwtToken: jwt),
        httpClient: mockClient,
      );

      final result = await client.submitScore(
        ScoreEntry(
          gameId: gameId,
          playerName: 'VIPER',
          score: 7600,
          sector: 3,
          achievedAt: DateTime.utc(2026, 12, 30, 19, 0),
          countryCode: 'TR',
          playerId: 'pid-999',
        ),
      );

      expect(sentBody['countryCode'], equals('TR'));
      expect(sentBody['playerId'], equals('pid-999'));
      expect(sentBody['score'], equals(7600));
      expect(result.synced, isTrue);
      expect(result.rank, equals(7));
    });

    test('syncPendingScores submits unsynced entries and marks them synced', () async {
      var postCount = 0;

      final mockClient = MockClient((request) async {
        postCount++;
        return http.Response(request.body, 200);
      });

      final pendingEntry = ScoreEntry(
        gameId: gameId,
        playerName: 'SAHIN',
        score: 5400,
        sector: 2,
        achievedAt: DateTime.utc(2026, 12, 30, 18, 0),
        countryCode: 'TR',
        playerId: 'pid-sync',
        synced: false,
      );
      await localRepository.saveScore(pendingEntry);
      expect(await localRepository.loadUnsyncedScores(gameId), hasLength(1));

      final client = OracleCloudLeaderboardClient(
        baseUrl: baseUrl,
        signer: HmacRequestSigner(hmacSecret: secret),
        localRepository: localRepository,
        httpClient: mockClient,
      );

      final syncedCount = await client.syncPendingScores(gameId);
      expect(syncedCount, equals(1));
      expect(postCount, equals(1));
      expect(await localRepository.loadUnsyncedScores(gameId), isEmpty);
    });
  });
}
