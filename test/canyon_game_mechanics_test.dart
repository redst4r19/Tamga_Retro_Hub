import 'package:canyon_strike/core/audio/sound_manager.dart';
import 'package:canyon_strike/games/canyon_strike/canyon_strike_config.dart';
import 'package:canyon_strike/games/canyon_strike/canyon_strike_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CanyonStrikeConfig speed curve & jet size', () {
    test('enlarged player jet dimensions and fixed bottom anchor', () {
      expect(kPlayerWidth, equals(48.0));
      expect(kPlayerHeight, equals(50.0));
      expect(kPlayerFixedY, equals(498.0));
      expect(SpeedMode.slow.playerViewportY, equals(kPlayerFixedY));
      expect(SpeedMode.cruise.playerViewportY, equals(kPlayerFixedY));
      expect(SpeedMode.boost.playerViewportY, equals(kPlayerFixedY));
    });

    test('cruise speed starts calm, ramps gently, then surges at high sectors', () {
      final s1 = SpeedMode.cruise.speedForSector(1);
      final s2 = SpeedMode.cruise.speedForSector(2);
      final s4 = SpeedMode.cruise.speedForSector(4);
      final s7 = SpeedMode.cruise.speedForSector(7);
      final s8 = SpeedMode.cruise.speedForSector(8);
      final s12 = SpeedMode.cruise.speedForSector(12);
      final s20 = SpeedMode.cruise.speedForSector(20);

      expect(s1, equals(96.0));
      expect(s2 - s1, equals(8.0));
      expect(s4 - s1, equals(24.0)); // gentle early increase
      expect(s7 - s4, equals(42.0)); // +14/sector mid-game
      expect(s8 - s7, equals(22.0)); // sharp high-level ramp
      expect(s12, equals(kSpeedCruise + kMaxSectorSpeedBonus));
      expect(s20, equals(s12)); // capped cleanly
    });
  });

  testWidgets(
      'Player stays locked at bottom of fixed viewport while river scrolls',
      (WidgetTester tester) async {
    final game = CanyonStrikeGame(
      soundManager: SoundManager(testMode: true),
      initialHighScore: 0,
      initialAutoFire: false,
      dragSensitivity: 1.0,
      seed: 42,
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 360,
          height: 640,
          child: GameWidget<CanyonStrikeGame>(game: game),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final initialCameraTopY = game.cameraTopY;

    // 1. Cruise inside safe opening zone (~1.5s -> 144px scroll).
    for (var i = 0; i < 90; i++) {
      game.update(1 / 60);
    }
    expect(game.camera.viewfinder.position, equals(Vector2.zero()));
    expect(game.playerScreenY, equals(kPlayerFixedY));

    // 2. Switch to boost briefly (~0.7s -> +103px scroll, still inside safe zone).
    game.setThrottle(SpeedMode.boost);
    for (var i = 0; i < 42; i++) {
      game.update(1 / 60);
    }
    await tester.pump();

    expect(game.camera.viewfinder.position, equals(Vector2.zero()));
    expect(game.playerScreenY, equals(kPlayerFixedY));
    expect(game.cameraTopY, lessThan(initialCameraTopY - 220.0));
    expect(game.phase, equals(GamePhase.playing));
  });
}
