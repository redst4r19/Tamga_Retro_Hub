import 'package:canyon_strike/core/audio/sound_manager.dart';
import 'package:canyon_strike/games/canyon_strike/canyon_strike_config.dart';
import 'package:canyon_strike/games/canyon_strike/canyon_strike_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CanyonStrikeConfig weapon cap & lateral speed rules', () {
    test('bulletCountForSector strictly caps active bullets at 1, 2 (S50), and 3 (S100+)', () {
      expect(bulletCountForSector(1), equals(1));
      expect(bulletCountForSector(10), equals(1));
      expect(bulletCountForSector(49), equals(1));
      expect(bulletCountForSector(50), equals(2));
      expect(bulletCountForSector(99), equals(2));
      expect(bulletCountForSector(100), equals(3));
      expect(bulletCountForSector(200), equals(3));
      expect(bulletCountForSector(500), equals(3));
    });

    test('lateralSpeedForSector starts calm, scales subtly, and boosts with agility crates', () {
      final s1 = lateralSpeedForSector(1);
      final s2 = lateralSpeedForSector(2);
      final s10 = lateralSpeedForSector(10);
      final s1WithPkg = lateralSpeedForSector(1, agilityPackages: 1);
      final s1WithMaxPkg = lateralSpeedForSector(1, agilityPackages: 10);
      final maxed = lateralSpeedForSector(200, agilityPackages: 5);

      expect(s1, equals(kBaseLateralSpeed));
      expect(s2, greaterThan(s1));
      expect(s10 - s1, closeTo(22.5, 0.01));
      expect(s1WithPkg - s1, closeTo(kAgilityPackageBonus, 0.01));
      expect(
        s1WithMaxPkg - s1,
        closeTo(kMaxAgilityPackages * kAgilityPackageBonus, 0.01),
      );
      expect(maxed, lessThanOrEqualTo(kMaxLateralSpeed));
    });

    test('scrollSpeedForSector starts calm, scales gently, and caps cleanly', () {
      final s1 = scrollSpeedForSector(1);
      final s5 = scrollSpeedForSector(5);
      final s10 = scrollSpeedForSector(10);
      final s100 = scrollSpeedForSector(100);

      expect(s1, equals(92.0));
      expect(s5, equals(112.0));
      expect(s10, equals(147.0));
      expect(s100, equals(kMaxScrollSpeed));
    });
  });

  testWidgets(
      'Sector 1 enforces single bullet on screen, bullet falso, and rate-limited steering',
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

    // Wait well past fire cooldown (40 * 16ms = 640ms > 240ms cooldown).
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Must strictly remain 1 active bullet while it is still on screen!
    expect(game.activeBolts.length, equals(1));
    expect(game.camera.viewfinder.position, equals(Vector2.zero()));
    expect(game.playerScreenY, equals(kPlayerFixedY));

    final bolt = game.activeBolts.first;
    final startBoltX = bolt.position.x;
    final startJetX = game.playerScreenX;

    // Issue a huge single drag right -> jet must move smoothly (rate-limited),
    // NOT teleport instantaneously 120px right in one frame!
    game.applyHorizontalDrag(120.0);
    await tester.pump(const Duration(milliseconds: 16));
    final jetDelta = game.playerScreenX - startJetX;
    expect(jetDelta, greaterThan(0.0));
    expect(jetDelta, lessThan(20.0));

    // Advance a few frames -> active bolt curves right ("falso").
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(bolt.position.x, greaterThan(startBoltX));
    expect(bolt.lateralVelocity, greaterThan(0.0));

    // Lifting finger stops residual drift cleanly.
    game.endHorizontalDrag();
    final settledJetX = game.playerScreenX;
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.playerScreenX, closeTo(settledJetX, 0.01));

    // Steering left bends the active bolt left.
    final peakRightX = bolt.position.x;
    game.applyHorizontalDrag(-50.0);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(bolt.position.x, lessThan(peakRightX));

    game.pauseEngine();
  });

  testWidgets('Sector 50 allows max 2 bullets and Sector 100 caps at max 3',
      (WidgetTester tester) async {
    final game50 = CanyonStrikeGame(
      soundManager: SoundManager(testMode: true),
      initialHighScore: 0,
      dragSensitivity: 1.0,
      initialSector: 50,
      seed: 42,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 640,
            child: GameWidget<CanyonStrikeGame>(game: game50),
          ),
        ),
      ),
    );
    for (var i = 0; i < 30 && !game50.isLoaded; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game50.currentBulletCount, equals(2));
    var maxBolts50 = 0;
    for (var i = 0; i < 65; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final count = game50.activeBolts.length;
      expect(count, lessThanOrEqualTo(2));
      if (count > maxBolts50) maxBolts50 = count;
    }
    expect(maxBolts50, equals(2));
    game50.pauseEngine();

    final game100 = CanyonStrikeGame(
      soundManager: SoundManager(testMode: true),
      initialHighScore: 0,
      dragSensitivity: 1.0,
      initialSector: 100,
      seed: 42,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 640,
            child: GameWidget<CanyonStrikeGame>(game: game100),
          ),
        ),
      ),
    );
    for (var i = 0; i < 30 && !game100.isLoaded; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game100.currentBulletCount, equals(3));
    var maxBolts100 = 0;
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final count = game100.activeBolts.length;
      expect(count, lessThanOrEqualTo(3));
      if (count > maxBolts100) maxBolts100 = count;
    }
    expect(maxBolts100, equals(3));
    game100.pauseEngine();
  });
}
