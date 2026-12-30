import 'package:canyon_strike/games/canyon_strike/canyon_strike_config.dart';
import 'package:canyon_strike/games/canyon_strike/level/canyon_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const testSeeds = <int>[42, 1337, 9999];
  const sliceTargetCount = 650;
  const maxWorldY = -sliceTargetCount * kSliceHeight;

  group('CanyonGenerator procedural invariants', () {
    for (final seed in testSeeds) {
      test('seed $seed preserves channel width, island clearance, and bridge rules across 650+ slices', () {
        final generator = CanyonGenerator(seed: seed);
        generator.generateUpTo(maxWorldY);

        expect(generator.sliceCount, greaterThanOrEqualTo(sliceTargetCount));

        final slices = generator.slicesInRange(maxWorldY, 0.0);
        expect(slices.length, greaterThanOrEqualTo(600));

        var islandSliceCount = 0;
        for (final slice in slices) {
          expect(
            slice.channelWidth,
            greaterThanOrEqualTo(kMinChannelWidth - 1e-6),
            reason: 'Seed $seed at y=${slice.worldY}: channelWidth too narrow',
          );
          expect(
            slice.leftWallX,
            greaterThanOrEqualTo(0.0),
          );
          expect(
            slice.rightWallX,
            lessThanOrEqualTo(kWorldWidth),
          );

          if (slice.hasIsland) {
            islandSliceCount++;
            expect(
              slice.isBridgeZone,
              isFalse,
              reason: 'Seed $seed at y=${slice.worldY}: island inside bridge zone',
            );
            final leftClearance = slice.islandLeftX - slice.leftWallX;
            final rightClearance = slice.rightWallX - slice.islandRightX;
            expect(
              leftClearance,
              greaterThanOrEqualTo(kMinIslandSideClearance - 1e-6),
              reason: 'Seed $seed at y=${slice.worldY}: left island clearance $leftClearance < $kMinIslandSideClearance',
            );
            expect(
              rightClearance,
              greaterThanOrEqualTo(kMinIslandSideClearance - 1e-6),
              reason: 'Seed $seed at y=${slice.worldY}: right island clearance $rightClearance < $kMinIslandSideClearance',
            );
            expect(
              slice.islandRightX,
              greaterThan(slice.islandLeftX),
            );
          }
        }

        expect(
          islandSliceCount,
          greaterThan(0),
          reason: 'Expected at least one island over $sliceTargetCount slices for seed $seed',
        );
      });

      test('seed $seed maintains fuel depot cadence inside navigable water', () {
        final generator = CanyonGenerator(seed: seed);
        generator.generateUpTo(maxWorldY);
        final spawns = generator.drainSpawns();

        final fuels = spawns
            .where((spawn) => spawn.kind == SpawnKind.fuel)
            .toList(growable: false);

        expect(fuels, isNotEmpty);

        var prevWorldY = 0.0;
        for (final fuel in fuels) {
          final gap = prevWorldY - fuel.worldY;
          expect(
            gap,
            lessThanOrEqualTo(1000.0),
            reason: 'Seed $seed: fuel gap $gap exceeded 1000 world units at y=${fuel.worldY}',
          );
          expect(gap, greaterThan(0.0));
          prevWorldY = fuel.worldY;

          final slice = generator.sliceAtWorldY(fuel.worldY);
          expect(slice, isNotNull, reason: 'No slice found at fuel y=${fuel.worldY}');
          expect(slice!.isBridgeZone, isFalse);

          expect(
            fuel.x,
            greaterThan(slice.leftWallX),
            reason: 'Seed $seed: fuel spawned inside left wall at y=${fuel.worldY}',
          );
          expect(
            fuel.x,
            lessThan(slice.rightWallX),
            reason: 'Seed $seed: fuel spawned inside right wall at y=${fuel.worldY}',
          );
          if (slice.hasIsland) {
            final outsideIsland =
                fuel.x < slice.islandLeftX || fuel.x > slice.islandRightX;
            expect(
              outsideIsland,
              isTrue,
              reason: 'Seed $seed: fuel spawned on island at y=${fuel.worldY}',
            );
          }
        }
      });

      test('seed $seed emits bridge checkpoints near expected kSectorLength intervals', () {
        final generator = CanyonGenerator(seed: seed);
        generator.generateUpTo(maxWorldY);
        final spawns = generator.drainSpawns();

        final bridges = spawns
            .where((spawn) => spawn.kind == SpawnKind.bridge)
            .toList(growable: false);

        final expectedCount = ((-maxWorldY) / kSectorLength).floor();
        expect(bridges.length, greaterThanOrEqualTo(expectedCount));

        for (var i = 0; i < expectedCount; i++) {
          final expectedSector = i + 1;
          final expectedWorldY = -expectedSector * kSectorLength;
          final bridge = bridges[i];

          expect(bridge.sector, equals(expectedSector));
          expect(
            (bridge.worldY - expectedWorldY).abs(),
            lessThanOrEqualTo(kSliceHeight),
            reason: 'Seed $seed: bridge $expectedSector spawned at ${bridge.worldY}, expected $expectedWorldY',
          );
          expect(bridge.bridgeWidth, greaterThanOrEqualTo(kMinChannelWidth));
        }
      });
    }

    test('isRectCollidingTerrain accurately detects walls, islands, and open water', () {
      final generator = CanyonGenerator(seed: 42);
      generator.generateUpTo(-800 * kSliceHeight);

      final slices = generator.slicesInRange(-800 * kSliceHeight, 0.0);
      final islandSlice = slices.firstWhere((slice) => slice.hasIsland);

      final midY = islandSlice.worldY - (kSliceHeight * 0.5);
      final halfH = 4.0;

      // Left cliff collision.
      expect(
        generator.isRectCollidingTerrain(
          islandSlice.leftWallX - 10.0,
          midY - halfH,
          islandSlice.leftWallX - 2.0,
          midY + halfH,
        ),
        isTrue,
      );

      // Right cliff collision.
      expect(
        generator.isRectCollidingTerrain(
          islandSlice.rightWallX + 2.0,
          midY - halfH,
          islandSlice.rightWallX + 10.0,
          midY + halfH,
        ),
        isTrue,
      );

      // Center island collision.
      final islandMidX = (islandSlice.islandLeftX + islandSlice.islandRightX) * 0.5;
      expect(
        generator.isRectCollidingTerrain(
          islandMidX - 2.0,
          midY - halfH,
          islandMidX + 2.0,
          midY + halfH,
        ),
        isTrue,
      );

      // Open water in left branch.
      final leftWaterMidX = (islandSlice.leftWallX + islandSlice.islandLeftX) * 0.5;
      expect(
        generator.isRectCollidingTerrain(
          leftWaterMidX - 2.0,
          midY - halfH,
          leftWaterMidX + 2.0,
          midY + halfH,
        ),
        isFalse,
      );

      // Open water in right branch.
      final rightWaterMidX = (islandSlice.islandRightX + islandSlice.rightWallX) * 0.5;
      expect(
        generator.isRectCollidingTerrain(
          rightWaterMidX - 2.0,
          midY - halfH,
          rightWaterMidX + 2.0,
          midY + halfH,
        ),
        isFalse,
      );
    });

    test('reset() yields deterministic identical slices and spawns for same seed', () {
      final generator = CanyonGenerator(seed: 1337);
      generator.generateUpTo(-300 * kSliceHeight);
      final firstSlices = generator.slicesInRange(-300 * kSliceHeight, 0.0);
      final firstSpawns = generator.drainSpawns();

      generator.reset(seed: 1337);
      generator.generateUpTo(-300 * kSliceHeight);
      final secondSlices = generator.slicesInRange(-300 * kSliceHeight, 0.0);
      final secondSpawns = generator.drainSpawns();

      expect(secondSlices.length, equals(firstSlices.length));
      for (var i = 0; i < firstSlices.length; i++) {
        final a = firstSlices[i];
        final b = secondSlices[i];
        expect(b.worldY, equals(a.worldY));
        expect(b.leftWallX, equals(a.leftWallX));
        expect(b.rightWallX, equals(a.rightWallX));
        expect(b.hasIsland, equals(a.hasIsland));
        expect(b.islandLeftX, equals(a.islandLeftX));
        expect(b.islandRightX, equals(a.islandRightX));
        expect(b.isBridgeZone, equals(a.isBridgeZone));
        expect(b.sector, equals(a.sector));
      }

      expect(secondSpawns.length, equals(firstSpawns.length));
      for (var i = 0; i < firstSpawns.length; i++) {
        final a = firstSpawns[i];
        final b = secondSpawns[i];
        expect(b.id, equals(a.id));
        expect(b.kind, equals(a.kind));
        expect(b.worldY, equals(a.worldY));
        expect(b.x, equals(a.x));
        expect(b.sector, equals(a.sector));
      }
    });
  });
}
