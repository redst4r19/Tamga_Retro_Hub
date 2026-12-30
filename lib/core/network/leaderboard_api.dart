import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../models/score_entry.dart';
import '../storage/local_score_repository.dart';

/// Contract for fetching and submitting leaderboard scores.
abstract class LeaderboardApiClient {
  Future<List<ScoreEntry>> fetchTopScores(String gameId, {int limit = 10});

  Future<ScoreEntry> submitScore(ScoreEntry entry);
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
class OracleCloudLeaderboardClient implements LeaderboardApiClient {
  OracleCloudLeaderboardClient({
    required this.baseUrl,
    required this.signer,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 8),
  }) : _httpClient = httpClient ?? http.Client();

  final Uri baseUrl;
  final HmacRequestSigner signer;
  final http.Client _httpClient;
  final Duration timeout;

  String _joinPath(String basePath, String suffix) {
    final cleanBase =
        basePath.endsWith('/') ? basePath.substring(0, basePath.length - 1) : basePath;
    final cleanSuffix = suffix.startsWith('/') ? suffix : '/$suffix';
    return '$cleanBase$cleanSuffix';
  }

  @override
  Future<List<ScoreEntry>> fetchTopScores(
    String gameId, {
    int limit = 10,
  }) async {
    final path = _joinPath(
      baseUrl.path,
      '/v1/games/${Uri.encodeComponent(gameId)}/leaderboard',
    );
    final uri = baseUrl.replace(
      path: path,
      queryParameters: <String, String>{'limit': limit.toString()},
    );
    final headers = signer.signHeaders(
      method: 'GET',
      path: path,
      body: '',
    );

    final response = await _httpClient.get(uri, headers: headers).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LeaderboardApiException(
        'Failed to fetch leaderboard: HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(response.body);
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['scores'] is List) {
      rawList = decoded['scores'] as List<dynamic>;
    } else if (decoded is Map && decoded['items'] is List) {
      rawList = decoded['items'] as List<dynamic>;
    } else {
      throw const LeaderboardApiException(
        'Unexpected leaderboard response format',
      );
    }

    return rawList
        .whereType<Map>()
        .map(
          (item) => ScoreEntry.fromJson(
            Map<String, dynamic>.from(item),
          ).copyWith(synced: true),
        )
        .toList(growable: false);
  }

  @override
  Future<ScoreEntry> submitScore(ScoreEntry entry) async {
    final path = _joinPath(
      baseUrl.path,
      '/v1/games/${Uri.encodeComponent(entry.gameId)}/scores',
    );
    final uri = baseUrl.replace(path: path);
    final body = jsonEncode(entry.toJson());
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
      return entry.copyWith(synced: true);
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map) {
      return ScoreEntry.fromJson(Map<String, dynamic>.from(decoded))
          .copyWith(synced: true);
    }
    return entry.copyWith(synced: true);
  }

  void close() {
    _httpClient.close();
  }
}

/// Offline leaderboard implementation backed by [LocalScoreRepository].
class LocalFallbackLeaderboardClient implements LeaderboardApiClient {
  LocalFallbackLeaderboardClient(this._repository);

  final LocalScoreRepository _repository;

  @override
  Future<List<ScoreEntry>> fetchTopScores(
    String gameId, {
    int limit = 10,
  }) async {
    final scores = await _repository.loadScores(gameId);
    return scores.take(limit).toList(growable: false);
  }

  @override
  Future<ScoreEntry> submitScore(ScoreEntry entry) async {
    await _repository.saveScore(entry);
    return entry.copyWith(synced: false);
  }
}

/// Runtime configuration describing whether an Oracle Cloud leaderboard endpoint
/// was supplied via `--dart-define=TAMGA_API_BASE_URL=...`.
class LeaderboardConfig {
  const LeaderboardConfig({this.baseUrl = envBaseUrl});

  static const String envBaseUrl = String.fromEnvironment('TAMGA_API_BASE_URL');

  final String baseUrl;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  String get statusLabel =>
      isConfigured ? 'Oracle Cloud Connected' : 'Offline Local Mode';
}

/// Provider exposing the active [LeaderboardConfig].
final leaderboardConfigProvider = Provider<LeaderboardConfig>(
  (ref) => const LeaderboardConfig(),
);

/// Provider exposing the active [LeaderboardApiClient].
/// Defaults to [LocalFallbackLeaderboardClient] until Oracle Cloud credentials
/// and endpoints are configured.
final leaderboardApiClientProvider = Provider<LeaderboardApiClient>((ref) {
  final repository = ref.watch(localScoreRepositoryProvider);
  return LocalFallbackLeaderboardClient(repository);
});
