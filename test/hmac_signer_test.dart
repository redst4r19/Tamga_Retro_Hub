import 'package:canyon_strike/core/network/leaderboard_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const secret = 'tamga-test-hmac-secret-key';
  const jwt = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.test.payload';
  const method = 'POST';
  const path = '/v1/games/canyon_strike/scores';
  const body = '{"gameId":"canyon_strike","playerName":"PILOT","score":4200}';
  const nonce = '00112233445566778899aabbccddeeff';
  final fixedTimestamp = DateTime.fromMillisecondsSinceEpoch(1735600000 * 1000, isUtc: true);

  group('HmacRequestSigner', () {
    test('signHeaders emits all required auth and HMAC headers', () {
      final signer = HmacRequestSigner(
        hmacSecret: secret,
        jwtToken: jwt,
      );

      final headers = signer.signHeaders(
        method: method,
        path: path,
        body: body,
        timestamp: fixedTimestamp,
        nonce: nonce,
      );

      expect(headers['Content-Type'], equals('application/json'));
      expect(headers['Authorization'], equals('Bearer $jwt'));
      expect(headers['X-Tamga-Timestamp'], equals('1735600000'));
      expect(headers['X-Tamga-Nonce'], equals(nonce));
      expect(headers['X-Tamga-Signature'], isNotNull);
      expect(headers['X-Tamga-Signature']!.length, equals(64));
    });

    test('omits Authorization header when jwtToken is null or blank', () {
      final signer = HmacRequestSigner(hmacSecret: secret, jwtToken: '   ');
      final headers = signer.signHeaders(
        method: 'GET',
        path: '/v1/games/canyon_strike/leaderboard',
        body: '',
        timestamp: fixedTimestamp,
        nonce: nonce,
      );

      expect(headers.containsKey('Authorization'), isFalse);
      expect(headers.containsKey('X-Tamga-Signature'), isTrue);
    });

    test('produces deterministic signatures for fixed timestamp and nonce', () {
      final signer = HmacRequestSigner(hmacSecret: secret, jwtToken: jwt);

      final first = signer.signHeaders(
        method: method,
        path: path,
        body: body,
        timestamp: fixedTimestamp,
        nonce: nonce,
      );
      final second = signer.signHeaders(
        method: method,
        path: path,
        body: body,
        timestamp: fixedTimestamp,
        nonce: nonce,
      );

      expect(second, equals(first));
    });

    test('verifySignature succeeds for authentic payload and fails on tampering', () {
      final signer = HmacRequestSigner(hmacSecret: secret, jwtToken: jwt);
      final headers = signer.signHeaders(
        method: method,
        path: path,
        body: body,
        timestamp: fixedTimestamp,
        nonce: nonce,
      );
      final signature = headers['X-Tamga-Signature']!;
      final timestampStr = headers['X-Tamga-Timestamp']!;

      expect(
        HmacRequestSigner.verifySignature(
          hmacSecret: secret,
          method: method,
          path: path,
          body: body,
          timestamp: timestampStr,
          nonce: nonce,
          signature: signature,
        ),
        isTrue,
      );

      // Tampered body.
      expect(
        HmacRequestSigner.verifySignature(
          hmacSecret: secret,
          method: method,
          path: path,
          body: '{"gameId":"canyon_strike","playerName":"PILOT","score":999999}',
          timestamp: timestampStr,
          nonce: nonce,
          signature: signature,
        ),
        isFalse,
      );

      // Tampered path.
      expect(
        HmacRequestSigner.verifySignature(
          hmacSecret: secret,
          method: method,
          path: '/v1/games/other_game/scores',
          body: body,
          timestamp: timestampStr,
          nonce: nonce,
          signature: signature,
        ),
        isFalse,
      );

      // Wrong secret.
      expect(
        HmacRequestSigner.verifySignature(
          hmacSecret: 'wrong-secret',
          method: method,
          path: path,
          body: body,
          timestamp: timestampStr,
          nonce: nonce,
          signature: signature,
        ),
        isFalse,
      );
    });
  });
}
