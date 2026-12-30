import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../models/country_catalog.dart';
import '../models/score_entry.dart';
import '../storage/local_score_repository.dart';

/// Contract for fetching local, country, and global leaderboard rankings and
/// submitting scores.
abstract class LeaderboardApiClient {
  Future<LeaderboardPage> fetchLeaderboard(
    String gameId, {
    LeaderboardScope scope = LeaderboardScope.local,
    String? countryCode,
    int limit = 50,
    String? playerId,
  });

  Future<List<ScoreEntry>> fetchTopScores(
    String gameId, {
    LeaderboardScope scope = LeaderboardScope.local,
    String? countryCode,
    int limit = 10,
  });

  Future<ScoreEntry> submitScore(ScoreEntry entry);

  Future<int> syncPendingScores(String gameId);
}

/// Immutable query key used by Riverpod providers for scoped leaderboards.
@immutable
class LeaderboardQuery {
  const LeaderboardQuery({
    required this.gameId,
    this.scope = LeaderboardScope.local,
    this.countryCode,
    this.limit = 50,
  });

  final String gameId;
  final LeaderboardScope scope;
  final String? countryCode;
  final int limit;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LeaderboardQuery &&
        other.gameId == gameId &&
        other.scope == scope &&
        other.countryCode == countryCode &&
        other.limit == limit;
  }

  @override
  int get hashCode => Object.hash(gameId, scope, countryCode, limit);
}

/// Exception thrown when the remote leaderboard API returns a non-2xx response
/// or an unexpected payload.
class LeaderboardApiException implements Exception {
  const LeaderboardApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      'LeaderboardApiException(statusCode: $statusCode, message: $message)';
}

/// Signs outbound Oracle Cloud leaderboard requests using HMAC-SHA256 and
/// optional JWT Bearer authentication.
///
/// Canonical string format:
/// `METHOD\nPATH\nTIMESTAMP\nNONCE\nBODY_SHA256`
class HmacRequestSigner {
  HmacRequestSigner({
    required String hmacSecret,
    this.jwtToken,
  }) : _hmacSecret = hmacSecret;

  final String _hmacSecret;
  final String? jwtToken;

  static final Random _secureRandom = Random.secure();

  /// Computes lowercase hex SHA-256 of the UTF-8 encoded [body].
  static String computeBodySha256(String body) {
    return sha256.convert(utf8.encode(body)).toString();
  }

  /// Builds the canonical string signed by HMAC-SHA256.
  static String computeCanonical({
    required String method,
    required String path,
    required String timestamp,
    required String nonce,
    required String body,
  }) {
    final normalizedMethod = method.toUpperCase();
    final bodyHash = computeBodySha256(body);
    return '$normalizedMethod\n$path\n$timestamp\n$nonce\n$bodyHash';
  }

  /// Computes the lowercase hex HMAC-SHA256 signature for [canonical].
  String computeSignature(String canonical) {
    final hmac = Hmac(sha256, utf8.encode(_hmacSecret));
    return hmac.convert(utf8.encode(canonical)).toString();
  }

  /// Produces signed HTTP headers for a request.
  Map<String, String> signHeaders({
    required String method,
    required String path,
    required String body,
    DateTime? timestamp,
    String? nonce,
  }) {
    final epochSeconds =
        ((timestamp ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000)
            .toString();
    final resolvedNonce =
        (nonce != null && nonce.isNotEmpty) ? nonce : _generateNonce();
    final canonical = computeCanonical(
      method: method,
      path: path,
      timestamp: epochSeconds,
      nonce: resolvedNonce,
      body: body,
    );
    final signature = computeSignature(canonical);

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'X-Tamga-Timestamp': epochSeconds,
      'X-Tamga-Nonce': resolvedNonce,
      'X-Tamga-Signature': signature,
    };

    final token = jwtToken?.trim();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Verifies a received HMAC-SHA256 signature in constant time.
  static bool verifySignature({
    required String hmacSecret,
    required String method,
    required String path,
    required String body,
    required String timestamp,
    required String nonce,
    required String signature,
  }) {
    final signer = HmacRequestSigner(hmacSecret: hmacSecret);
    final canonical = computeCanonical(
      method: method,
      path: path,
      timestamp: timestamp,
      nonce: nonce,
      body: body,
    );
    final expected = signer.computeSignature(canonical);
    return _constantTimeEquals(expected, signature.toLowerCase());
  }

  static String _generateNonce() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Oracle Cloud REST leaderboard client protected by JWT + HMAC-SHA256 signing.
/// Supports both global (worldwide) and country-scoped rankings.
class OracleCloudLeaderboardClient implements LeaderboardApiClient {
  OracleCloudLeaderboardClient({
    required this.baseUrl,
    required this.signer,
    this.localRepository,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 8),
  }) : _httpClient = httpClient ?? http.Client();

  final Uri baseUrl;
  final HmacRequestSigner signer;
  final LocalScoreRepository? localRepository;
  final http.Client _httpClient;
  final Duration timeout;

  String _joinPath(String basePath, String suffix) {
    final cleanBase = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    final cleanSuffix = suffix.startsWith('/') ? suffix : '/$suffix';
    return '$cleanBase$cleanSuffix';
  }

  List<ScoreEntry> _withRanks(List<ScoreEntry> entries) {
    return List<ScoreEntry>.generate(
      entries.length,
      (index) => entries[index].rank != null
          ? entries[index]
          : entries[index].copyWith(rank: index + 1),
      growable: false,
    );
  }

  @override
  Future<LeaderboardPage> fetchLeaderboard(
    String gameId, {
    LeaderboardScope scope = LeaderboardScope.local,
    String? countryCode,
    int limit = 50,
    String? playerId,
  }) async {
    if (scope == LeaderboardScope.local && localRepository != null) {
      final localScores = await localRepository!.loadScores(gameId);
      final ranked = _withRanks(
        localScores.take(limit).toList(growable: false),
      );
      return LeaderboardPage(
        gameId: gameId,
        scope: LeaderboardScope.local,
        entries: ranked,
        playerEntry: ranked.isNotEmpty ? ranked.first : null,
        totalPlayers: ranked.length,
        isOfflineFallback: false,
        fetchedAt: DateTime.now().toUtc(),
      );
    }

    final remoteScope = scope == LeaderboardScope.local
        ? LeaderboardScope.global
        : scope;
    final normalizedCountry = remoteScope == LeaderboardScope.country
        ? normalizeCountryCode(countryCode)
        : null;

    final path = _joinPath(
      baseUrl.path,
      '/v1/games/${Uri.encodeComponent(gameId)}/leaderboard',
    );
    final queryParams = <String, String>{
      'scope': remoteScope.apiValue,
      'limit': limit.toString(),
    };
    if (normalizedCountry != null) {
      queryParams['country'] = normalizedCountry;
    }
    if (playerId != null && playerId.trim().isNotEmpty) {
      queryParams['playerId'] = playerId.trim();
    }

    final uri = baseUrl.replace(
      path: path,
      queryParameters: queryParams,
    );
    final headers = signer.signHeaders(
      method: 'GET',
      path: path,
      body: '',
    );

    final response =
        await _httpClient.get(uri, headers: headers).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LeaderboardApiException(
        'Failed to fetch leaderboard: HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(response.body);
    final List<dynamic> rawList;
    ScoreEntry? playerEntry;
    var totalPlayers = 0;

    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map) {
      final scoresNode = decoded['scores'] ?? decoded['items'];
      if (scoresNode is! List) {
        throw const LeaderboardApiException(
          'Unexpected leaderboard response format',
        );
      }
      rawList = scoresNode;

      final rawPlayerEntry = decoded['playerEntry'];
      if (rawPlayerEntry is Map) {
        playerEntry = ScoreEntry.fromJson(
          Map<String, dynamic>.from(rawPlayerEntry),
        ).copyWith(synced: true);
      }

      final rawTotal = decoded['totalPlayers'];
      if (rawTotal is num) {
        totalPlayers = rawTotal.toInt();
      }
    } else {
      throw const LeaderboardApiException(
        'Unexpected leaderboard response format',
      );
    }

    final parsedEntries = _withRanks(
      rawList
          .whereType<Map>()
          .map(
            (item) => ScoreEntry.fromJson(
              Map<String, dynamic>.from(item),
            ).copyWith(synced: true),
          )
          .toList(growable: false),
    );

    return LeaderboardPage(
      gameId: gameId,
      scope: remoteScope,
      countryCode: normalizedCountry,
      entries: parsedEntries,
      playerEntry: playerEntry,
      totalPlayers: totalPlayers > 0 ? totalPlayers : parsedEntries.length,
      isOfflineFallback: false,
      fetchedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<List<ScoreEntry>> fetchTopScores(
    String gameId, {
    LeaderboardScope scope = LeaderboardScope.local,
    String? countryCode,
    int limit = 10,
  }) async {
    final page = await fetchLeaderboard(
      gameId,
      scope: scope,
      countryCode: countryCode,
      limit: limit,
    );
    return page.entries.take(limit).toList(growable: false);
  }

  @override
  Future<ScoreEntry> submitScore(ScoreEntry entry) async {
    final path = _joinPath(
      baseUrl.path,
      '/v1/games/${Uri.encodeComponent(entry.gameId)}/scores',
    );
    final uri = baseUrl.replace(path: path);
    final normalizedEntry = entry.copyWith(
      countryCode: normalizeCountryCode(entry.countryCode),
    );
    final body = jsonEncode(normalizedEntry.toJson());
    final headers = signer.signHeaders(
      method: 'POST',
      path: path,
      body: body,
    );

    final response = await _httpClient
        .post(uri, headers: headers, body: body)
        .timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LeaderboardApiException(
        'Failed to submit score: HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }

    if (response.body.trim().isEmpty) {
      return normalizedEntry.copyWith(synced: true);
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map) {
      return ScoreEntry.fromJson(Map<String, dynamic>.from(decoded))
          .copyWith(synced: true);
    }
    return normalizedEntry.copyWith(synced: true);
  }

  @override
  Future<int> syncPendingScores(String gameId) async {
    final repo = localRepository;
    if (repo == null) return 0;

    final pending = await repo.loadUnsyncedScores(gameId);
    var syncedCount = 0;
    for (final entry in pending) {
      try {
        await submitScore(entry);
        await repo.markScoreSynced(entry);
        syncedCount++;
      } catch (_) {
        // Keep remaining unsynced records queued for the next retry.
        continue;
      }
    }
    return syncedCount;
  }

  void close() {
    _httpClient.close();
  }
}

/// Offline leaderboard implementation backed by [LocalScoreRepository].
class LocalFallbackLeaderboardClient implements LeaderboardApiClient {
  LocalFallbackLeaderboardClient(this._repository);

  final LocalScoreRepository _repository;

  List<ScoreEntry> _withRanks(List<ScoreEntry> entries) {
    return List<ScoreEntry>.generate(
      entries.length,
      (index) => entries[index].copyWith(rank: index + 1),
      growable: false,
    );
  }

  @override
  Future<LeaderboardPage> fetchLeaderboard(
    String gameId, {
    LeaderboardScope scope = LeaderboardScope.local,
    String? countryCode,
    int limit = 50,
    String? playerId,
  }) async {
    final localScores = await _repository.loadScores(gameId);
    final now = DateTime.now().toUtc();

    if (scope == LeaderboardScope.country) {
      final normalized = normalizeCountryCode(countryCode);
      final filtered = localScores
          .where(
            (entry) => normalizeCountryCode(entry.countryCode) == normalized,
          )
          .take(limit)
          .toList(growable: false);
      final ranked = _withRanks(filtered);
      return LeaderboardPage(
        gameId: gameId,
        scope: LeaderboardScope.country,
        countryCode: normalized,
        entries: ranked,
        playerEntry: ranked.isNotEmpty ? ranked.first : null,
        totalPlayers: ranked.length,
        isOfflineFallback: true,
        fetchedAt: now,
      );
    }

    final ranked = _withRanks(
      localScores.take(limit).toList(growable: false),
    );
    return LeaderboardPage(
      gameId: gameId,
      scope: scope,
      countryCode: scope == LeaderboardScope.global ? null : countryCode,
      entries: ranked,
      playerEntry: ranked.isNotEmpty ? ranked.first : null,
      totalPlayers: ranked.length,
      isOfflineFallback: scope != LeaderboardScope.local,
      fetchedAt: now,
    );
  }

  @override
  Future<List<ScoreEntry>> fetchTopScores(
    String gameId, {
    LeaderboardScope scope = LeaderboardScope.local,
    String? countryCode,
    int limit = 10,
  }) async {
    final page = await fetchLeaderboard(
      gameId,
      scope: scope,
      countryCode: countryCode,
      limit: limit,
    );
    return page.entries.take(limit).toList(growable: false);
  }

  @override
  Future<ScoreEntry> submitScore(ScoreEntry entry) async {
    await _repository.saveScore(entry);
    return entry.copyWith(synced: false);
  }

  @override
  Future<int> syncPendingScores(String gameId) async => 0;
}

/// Runtime configuration describing whether an Oracle Cloud leaderboard endpoint
/// was supplied via `--dart-define=TAMGA_API_BASE_URL=...`,
/// `--dart-define=TAMGA_HMAC_SECRET=...`, and `--dart-define=TAMGA_API_JWT=...`.
class LeaderboardConfig {
  const LeaderboardConfig({
    this.baseUrl = envBaseUrl,
    this.hmacSecret = envHmacSecret,
    this.jwtToken = envJwtToken,
  });

  static const String envBaseUrl = String.fromEnvironment('TAMGA_API_BASE_URL');
  static const String envHmacSecret =
      String.fromEnvironment('TAMGA_HMAC_SECRET');
  static const String envJwtToken = String.fromEnvironment('TAMGA_API_JWT');

  final String baseUrl;
  final String hmacSecret;
  final String jwtToken;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  bool get hasSigningSecret => hmacSecret.trim().isNotEmpty;

  bool get isCloudReady => isConfigured && hasSigningSecret;

  String get statusLabel =>
      isCloudReady ? 'Oracle Cloud Bağlı' : 'Yerel Mod (Bulut Hazır)';
}

/// Provider exposing the active [LeaderboardConfig].
final leaderboardConfigProvider = Provider<LeaderboardConfig>(
  (ref) => const LeaderboardConfig(),
);

/// Provider exposing the active [LeaderboardApiClient].
/// Switches automatically to [OracleCloudLeaderboardClient] when both
/// `TAMGA_API_BASE_URL` and `TAMGA_HMAC_SECRET` are provided at build time.
final leaderboardApiClientProvider = Provider<LeaderboardApiClient>((ref) {
  final config = ref.watch(leaderboardConfigProvider);
  final repository = ref.watch(localScoreRepositoryProvider);

  if (config.isCloudReady) {
    final parsed = Uri.tryParse(config.baseUrl.trim());
    if (parsed != null && parsed.hasScheme) {
      return OracleCloudLeaderboardClient(
        baseUrl: parsed,
        signer: HmacRequestSigner(
          hmacSecret: config.hmacSecret,
          jwtToken: config.jwtToken,
        ),
        localRepository: repository,
      );
    }
  }
  return LocalFallbackLeaderboardClient(repository);
});

/// Provider returning a scoped [LeaderboardPage] (local, country, or global).
final leaderboardPageProvider =
    FutureProvider.family<LeaderboardPage, LeaderboardQuery>(
  (ref, query) async {
    final client = ref.watch(leaderboardApiClientProvider);
    final playerId = await ref.watch(playerIdProvider.future);
    return client.fetchLeaderboard(
      query.gameId,
      scope: query.scope,
      countryCode: query.countryCode,
      limit: query.limit,
      playerId: playerId,
    );
  },
);
