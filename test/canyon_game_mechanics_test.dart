import 'package:canyon_strike/core/audio/sound_manager.dart';
import 'package:canyon_strike/games/canyon_strike/canyon_strike_config.dart';
import 'package:canyon_strike/games/canyon_strike/canyon_strike_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CanyonStrikeConfig progression & constants', () {
    test('enlarged player jet and lower bottom anchor', () {
      expect(kPlayerWidth, equals(48.0));
      expect(kPlayerHeight, equals(50.0));
      expect(kPlayerFixedY, equals(545.0));
      expect(kPlayerFireCooldown, equals(0.44));
      expect(kBoltRelativeSpeed, equals(300.0));
    });

    test('bulletCountForSector matches 10, 25, 50, 100, and every +100 levels', () {
      expect(bulletCountForSector(1), equals(1));
      expect(bulletCountForSector(9), equals(1));
      expect(bulletCountForSector(10), equals(2));
      expect(bulletCountForSector(24), equals(2));
      expect(bulletCountForSector(25), equals(3));
      expect(bulletCountForSector(49), equals(3));
      expect(bulletCountForSector(50), equals(4));
      expect(bulletCountForSector(99), equals(4));
      expect(bulletCountForSector(100), equals(5));
      expect(bulletCountForSector(199), equals(5));
      expect(bulletCountForSector(200), equals(6));
      expect(bulletCountForSector(300), equals(7));
      expect(bulletCountForSector(400), equals(8));
    });

    test('scrollSpeedForSector starts calm, scales gently, and caps cleanly', () {
      final s1 = scrollSpeedForSector(1);
      final s5 = scrollSpeedForSector(5);
      final s10 = scrollSpeedForSector(10);
      final s25 = scrollSpeedForSector(25);
      final s100 = scrollSpeedForSector(100);

      expect(s1, equals(92.0));
      expect(s5, equals(112.0)); // +5/sector
      expect(s10, equals(147.0)); // +7/sector mid-game
      expect(s25, greaterThan(s10));
      expect(s25, lessThanOrEqualTo(kMaxScrollSpeed));
      expect(s100, equals(kMaxScrollSpeed));
    });
  });

  testWidgets(
      'Auto-fire spawns single bolt that curves (falso) with player steering',
      (WidgetTester tester) async {
    final game = CanyonStrikeGame(
      soundManager: SoundManager(testMode: true),
      initialHighScore: 0,
      dragSensitivity: 1.0,
      seed: 42,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 640,
            child: GameWidget<CanyonStrikeGame>(game: game),
          ),
        ),
      ),
    );

    for (var i = 0; i < 30 && !game.isLoaded; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.isLoaded, isTrue);

    final initialCameraTopY = game.cameraTopY;

    // Wait for calm always-on auto-fire to emit the first single bolt.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.activeBolts.length, equals(1));
    expect(game.camera.viewfinder.position, equals(Vector2.zero()));
    expect(game.playerScreenY, equals(kPlayerFixedY));

    final bolt = game.activeBolts.first;
    final startBoltX = bolt.position.x;

    // Steer jet RIGHT -> active bolt curves RIGHT ("falso").
    game.applyHorizontalDrag(16.0);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));

    expect(bolt.position.x, greaterThan(startBoltX));
    expect(bolt.lateralVelocity, greaterThan(0.0));

    // Steer jet strongly LEFT -> active bolt bends LEFT.
    final peakRightX = bolt.position.x;
    game.applyHorizontalDrag(-32.0);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));

    expect(bolt.position.x, lessThan(peakRightX));
    expect(bolt.lateralVelocity, lessThan(0.0));
    expect(game.cameraTopY, lessThan(initialCameraTopY));

    game.pauseEngine();
  });

  testWidgets('Sector 10 fires 2 bolts per automatic volley',
      (WidgetTester tester) async {
    final game = CanyonStrikeGame(
      soundManager: SoundManager(testMode: true),
      initialHighScore: 0,
      dragSensitivity: 1.0,
      initialSector: 10,
      seed: 42,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 640,
            child: GameWidget<CanyonStrikeGame>(game: game),
          ),
        ),
      ),
    );

    for (var i = 0; i < 30 && !game.isLoaded; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.isLoaded, isTrue);
    expect(game.currentBulletCount, equals(2));

    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.activeBolts.length, equals(2));

    game.pauseEngine();
  });
}
