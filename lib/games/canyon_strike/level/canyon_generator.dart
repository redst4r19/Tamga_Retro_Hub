import 'dart:math' as math;

import '../canyon_strike_config.dart';

/// A single horizontal slice of procedural canyon river geometry.
///
/// Slice `i` sits at `worldY = -i * kSliceHeight` and covers the vertical span
/// `[worldY - kSliceHeight, worldY]` as the player advances toward negative Y.
class CanyonSlice {
  const CanyonSlice({
    required this.worldY,
    required this.leftWallX,
    required this.rightWallX,
    required this.islandLeftX,
    required this.islandRightX,
    required this.hasIsland,
    required this.isBridgeZone,
    required this.sector,
  });

  final double worldY;
  final double leftWallX;
  final double rightWallX;
  final double islandLeftX;
  final double islandRightX;
  final bool hasIsland;
  final bool isBridgeZone;
  final int sector;

  double get channelWidth => rightWallX - leftWallX;

  double get islandWidth => hasIsland ? (islandRightX - islandLeftX) : 0.0;
}

/// Entity types emitted by [CanyonGenerator].
enum SpawnKind {
  boat,
  chopper,
  striker,
  fuel,
  speedBoost,
  bridge,
}

/// Immutable spawn request emitted when procedural slices are generated.
class SpawnDescriptor {
  const SpawnDescriptor({
    required this.id,
    required this.worldY,
    required this.x,
    required this.kind,
    required this.facingRight,
    required this.patrolMinX,
    required this.patrolMaxX,
    required this.bridgeWidth,
    required this.sector,
  });

  final int id;
  final double worldY;
  final double x;
  final SpawnKind kind;
  final bool facingRight;
  final double patrolMinX;
  final double patrolMaxX;
  final double bridgeWidth;
  final int sector;
}

/// Pure Dart deterministic procedural canyon & encounter generator.
///
/// World coordinate convention:
/// - Player advances UP the screen toward NEGATIVE `worldY`.
/// - Starting slice sits at `worldY = 0.0` (`leftWallX = 50`, `rightWallX = 310`).
/// - New slices are generated upward (`-32, -64, -96, ...`) via [generateUpTo].
/// - Distant slices behind the player are pruned via [pruneBelow].
class CanyonGenerator {
  CanyonGenerator({int seed = 42}) : _seed = seed {
    reset(seed: seed);
  }

  static const int _slicesPerSector = 100; // 3200.0 / 32.0
  static const int _bridgeHalfBand = 2; // 5 slices wide (index-2 .. index+2)
  static const int _bridgeFunnelSlices = 6;
  static const double _minBankMargin = 22.0;

  int _seed;
  late math.Random _rng;

  final List<CanyonSlice> _slices = <CanyonSlice>[];
  final List<SpawnDescriptor> _pendingSpawns = <SpawnDescriptor>[];

  int _baseIndex = 0;
  int _nextIndex = 0;
  int _nextSpawnId = 1;

  // River bank steering state.
  double _currentCenterX = kWorldWidth * 0.5;
  double _targetCenterX = kWorldWidth * 0.5;
  double _currentWidth = 260.0;
  double _targetWidth = 250.0;
  int _wallPatternCountdown = 10;

  // Bridge throat cache per sector number (1-based).
  final Map<int, ({double left, double right})> _bridgeThroats =
      <int, ({double left, double right})>{};

  // Island state machine.
  bool _inIsland = false;
  int _islandRemainingSlices = 0;
  int _islandTotalSlices = 0;
  int _islandCooldownSlices = 14;
  double _islandOffsetFromCenter = 0.0;
  double _islandMaxWidth = 44.0;

  // Fuel, rare speed package & enemy pacing trackers (measured in slice indices).
  int _lastFuelSliceIndex = 0;
  int _nextFuelSliceIndex = 24;
  int _nextSpeedBoostSliceIndex = 190;
  int _nextEnemySliceIndex = 14;

  /// Number of slices currently retained in memory.
  int get sliceCount => _slices.length;

  /// Resets generator state deterministically for a fresh run.
  void reset({int? seed}) {
    if (seed != null) {
      _seed = seed;
    }
    _rng = math.Random(_seed);
    _slices.clear();
    _pendingSpawns.clear();
    _bridgeThroats.clear();

    _baseIndex = 0;
    _nextIndex = 0;
    _nextSpawnId = 1;

    _currentCenterX = kWorldWidth * 0.5;
    _targetCenterX = kWorldWidth * 0.5;
    _currentWidth = 260.0;
    _targetWidth = 250.0;
    _wallPatternCountdown = 8;

    _inIsland = false;
    _islandRemainingSlices = 0;
    _islandTotalSlices = 0;
    _islandCooldownSlices = 16;
    _islandOffsetFromCenter = 0.0;
    _islandMaxWidth = 44.0;

    _lastFuelSliceIndex = 0;
    _nextFuelSliceIndex = _pickNextFuelSliceIndex(0);
    _nextSpeedBoostSliceIndex = 175 + _rng.nextInt(80);
    _nextEnemySliceIndex = 13;

    // Emit generous opening slice at worldY = 0.0.
    _slices.add(
      const CanyonSlice(
        worldY: 0.0,
        leftWallX: 50.0,
        rightWallX: 310.0,
        islandLeftX: 0.0,
        islandRightX: 0.0,
        hasIsland: false,
        isBridgeZone: false,
        sector: 1,
      ),
    );
    _nextIndex = 1;
  }

  /// Generates slices upward until `minWorldY` (inclusive, plus one slice
  /// margin) is covered.
  void generateUpTo(double minWorldY) {
    while (-_nextIndex * kSliceHeight >= minWorldY - kSliceHeight) {
      _generateSlice(_nextIndex);
      _nextIndex++;
    }
  }

  /// Drops slices whose `worldY > maxWorldY` (far behind the player) to keep
  /// memory strictly bounded.
  void pruneBelow(double maxWorldY) {
    var removeCount = 0;
    while (removeCount < _slices.length &&
        _slices[removeCount].worldY > maxWorldY) {
      removeCount++;
    }
    if (removeCount > 0) {
      _slices.removeRange(0, removeCount);
      _baseIndex += removeCount;
    }
  }

  /// Returns the slice covering [worldY], or `null` if out of retained bounds.
  CanyonSlice? sliceAtWorldY(double worldY) {
    if (worldY > 0.0) {
      return null;
    }
    final index = (-worldY / kSliceHeight).floor();
    final offset = index - _baseIndex;
    if (offset < 0 || offset >= _slices.length) {
      return null;
    }
    return _slices[offset];
  }

  /// Returns all retained slices overlapping vertical range `[minY, maxY]`,
  /// ordered from lowest index (closest to `0`) to highest index (most negative).
  List<CanyonSlice> slicesInRange(double minY, double maxY) {
    if (_slices.isEmpty) return const <CanyonSlice>[];
    final lowY = minY < maxY ? minY : maxY;
    final highY = minY < maxY ? maxY : minY;

    final startIndex = math.max(
      _baseIndex,
      ((-highY) / kSliceHeight).floor() - 1,
    );
    final endIndex = math.min(
      _baseIndex + _slices.length - 1,
      ((-lowY) / kSliceHeight).ceil() + 1,
    );
    if (startIndex > endIndex) return const <CanyonSlice>[];

    final result = <CanyonSlice>[];
    for (var idx = startIndex; idx <= endIndex; idx++) {
      final slice = _slices[idx - _baseIndex];
      final sliceTop = slice.worldY - kSliceHeight;
      final sliceBottom = slice.worldY;
      if (sliceBottom >= lowY && sliceTop <= highY) {
        result.add(slice);
      }
    }
    return result;
  }

  /// Returns and clears all newly queued spawn descriptors since the last call.
  List<SpawnDescriptor> drainSpawns() {
    if (_pendingSpawns.isEmpty) {
      return const <SpawnDescriptor>[];
    }
    final drained = List<SpawnDescriptor>.from(_pendingSpawns);
    _pendingSpawns.clear();
    return drained;
  }

  /// Checks whether the world-space rectangle overlaps left cliff, right cliff,
  /// or a center island on any intersecting canyon slice.
  bool isRectCollidingTerrain(
    double left,
    double top,
    double right,
    double bottom,
  ) {
    final rectLeft = left < right ? left : right;
    final rectRight = left < right ? right : left;
    final rectMinY = top < bottom ? top : bottom;
    final rectMaxY = top < bottom ? bottom : top;

    if (rectMinY == rectMaxY) {
      final slice = sliceAtWorldY(rectMinY);
      if (slice == null) return false;
      return _isHorizontalOverlapWithTerrain(slice, rectLeft, rectRight);
    }

    final candidates = slicesInRange(rectMinY, rectMaxY);
    for (final slice in candidates) {
      final sliceTop = slice.worldY - kSliceHeight;
      final sliceBottom = slice.worldY;
      if (sliceBottom > rectMinY && sliceTop < rectMaxY) {
        if (_isHorizontalOverlapWithTerrain(slice, rectLeft, rectRight)) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isHorizontalOverlapWithTerrain(
    CanyonSlice slice,
    double rectLeft,
    double rectRight,
  ) {
    if (rectLeft < slice.leftWallX || rectRight > slice.rightWallX) {
      return true;
    }
    if (slice.hasIsland &&
        rectRight > slice.islandLeftX &&
        rectLeft < slice.islandRightX) {
      return true;
    }
    return false;
  }

  int _sectorForSliceIndex(int index) {
    if (index <= 0) return 1;
    return ((index - 1) ~/ _slicesPerSector) + 1;
  }

  bool _isBridgeZoneIndex(int index) {
    if (index < _slicesPerSector - _bridgeHalfBand) return false;
    final nearestBridge =
        ((index + _slicesPerSector ~/ 2) ~/ _slicesPerSector) *
            _slicesPerSector;
    if (nearestBridge <= 0) return false;
    return (index - nearestBridge).abs() <= _bridgeHalfBand;
  }

  int _nearestBridgeIndex(int index) {
    final sectorNum = math.max(
      1,
      ((index + _slicesPerSector ~/ 2) ~/ _slicesPerSector),
    );
    return sectorNum * _slicesPerSector;
  }

  ({double left, double right}) _throatForBridgeSector(int bridgeSector) {
    return _bridgeThroats.putIfAbsent(bridgeSector, () {
      final throatWidth = 124.0 + _rng.nextDouble() * 20.0; // [124, 144]
      final centerJitter = (_rng.nextDouble() * 52.0) - 26.0;
      final halfW = throatWidth * 0.5;
      final center = (kWorldWidth * 0.5 + centerJitter)
          .clamp(48.0 + halfW, kWorldWidth - 48.0 - halfW)
          .toDouble();
      return (left: center - halfW, right: center + halfW);
    });
  }

  int _pickNextFuelSliceIndex(int fromSliceIndex) {
    // 22..29 slices => 704..928 world units (strictly inside [680, 960]).
    const minDelta = 22;
    const maxDelta = 29;
    final desired = fromSliceIndex + minDelta + _rng.nextInt(maxDelta - minDelta + 1);
    if (!_isBridgeZoneIndex(desired)) {
      return desired;
    }
    // Bridge zone is 5 slices wide while [minDelta, maxDelta] has 8 slices,
    // so a valid non-bridge slice always exists within the strict window.
    for (var offset = 1; offset <= 7; offset++) {
      final earlier = desired - offset;
      if (earlier >= fromSliceIndex + minDelta && !_isBridgeZoneIndex(earlier)) {
        return earlier;
      }
      final later = desired + offset;
      if (later <= fromSliceIndex + maxDelta && !_isBridgeZoneIndex(later)) {
        return later;
      }
    }
    return desired;
  }

  void _generateSlice(int index) {
    final worldY = -index * kSliceHeight;
    final sector = _sectorForSliceIndex(index);
    final nearestBridge = _nearestBridgeIndex(index);
    final distToBridge = (index - nearestBridge).abs();
    final isBridgeZone = nearestBridge > 0 && distToBridge <= _bridgeHalfBand;
    final isNearBridge =
        nearestBridge > 0 && distToBridge <= (_bridgeHalfBand + _bridgeFunnelSlices);
    final inOpeningSafeZone = worldY > -kOpeningSafeZoneHeight;

    final prevSlice = _slices.isNotEmpty ? _slices.last : null;

    double leftWallX;
    double rightWallX;

    if (isBridgeZone) {
      final bridgeSector = nearestBridge ~/ _slicesPerSector;
      final throat = _throatForBridgeSector(bridgeSector);
      leftWallX = throat.left;
      rightWallX = throat.right;
      _currentCenterX = (leftWallX + rightWallX) * 0.5;
      _currentWidth = rightWallX - leftWallX;
    } else if (isNearBridge) {
      final bridgeSector = nearestBridge ~/ _slicesPerSector;
      final throat = _throatForBridgeSector(bridgeSector);
      final throatCenter = (throat.left + throat.right) * 0.5;
      final throatWidth = throat.right - throat.left;

      final approaching = index < nearestBridge;
      final stepsFromZone = distToBridge - _bridgeHalfBand; // 1.._bridgeFunnelSlices
      final blend = approaching
          ? (1.0 - (stepsFromZone / (_bridgeFunnelSlices + 1)))
              .clamp(0.18, 0.85)
              .toDouble()
          : 0.28;

      if (approaching) {
        _currentCenterX = _lerp(_currentCenterX, throatCenter, blend);
        _currentWidth = _lerp(_currentWidth, throatWidth, blend);
      } else {
        // Re-open channel smoothly after crossing a bridge.
        final reopenWidth = (205.0 - math.min(sector - 1, 5) * 6.0)
            .clamp(165.0, 215.0)
            .toDouble();
        _currentWidth = _lerp(_currentWidth, reopenWidth, blend);
        _currentCenterX = _lerp(_currentCenterX, kWorldWidth * 0.5, 0.22);
      }

      final clamped = _clampBanks(_currentCenterX, _currentWidth);
      leftWallX = clamped.left;
      rightWallX = clamped.right;
    } else if (inOpeningSafeZone) {
      // Wide, welcoming canyon mouth for smooth takeoff.
      final gentleDrift = (_rng.nextDouble() * 10.0) - 5.0;
      _currentCenterX =
          (_currentCenterX + gentleDrift).clamp(155.0, 205.0).toDouble();
      _currentWidth =
          (_currentWidth + (_rng.nextDouble() * 12.0 - 6.0))
              .clamp(215.0, 265.0)
              .toDouble();
      final clamped = _clampBanks(_currentCenterX, _currentWidth);
      leftWallX = clamped.left;
      rightWallX = clamped.right;
    } else {
      _wallPatternCountdown--;
      if (_wallPatternCountdown <= 0) {
        _chooseNextWallTarget(sector);
      }

      const maxStepWidth = 14.0;
      const maxStepCenter = 12.0;
      _currentWidth += (_targetWidth - _currentWidth)
          .clamp(-maxStepWidth, maxStepWidth)
          .toDouble();
      _currentCenterX += (_targetCenterX - _currentCenterX)
          .clamp(-maxStepCenter, maxStepCenter)
          .toDouble();

      // Small rocky organic jitter on canyon walls.
      final jitter = (_rng.nextDouble() * 8.0) - 4.0;
      final clamped = _clampBanks(_currentCenterX + jitter * 0.5, _currentWidth);
      leftWallX = clamped.left;
      rightWallX = clamped.right;
      _currentCenterX = (leftWallX + rightWallX) * 0.5;
      _currentWidth = rightWallX - leftWallX;
    }

    // Hard guarantee on minimum navigable channel width.
    if (rightWallX - leftWallX < kMinChannelWidth) {
      final mid = (leftWallX + rightWallX) * 0.5;
      final halfMin = kMinChannelWidth * 0.5;
      final safeMid = mid
          .clamp(
            _minBankMargin + halfMin,
            kWorldWidth - _minBankMargin - halfMin,
          )
          .toDouble();
      leftWallX = safeMid - halfMin;
      rightWallX = safeMid + halfMin;
    }

    // Compute optional center island while upholding strict clearance invariants.
    var hasIsland = false;
    var islandLeftX = 0.0;
    var islandRightX = 0.0;

    final channelWidth = rightWallX - leftWallX;
    final islandAllowed = !inOpeningSafeZone &&
        !isBridgeZone &&
        !isNearBridge &&
        channelWidth >= kMinIslandChannelWidth;

    if (!islandAllowed) {
      _inIsland = false;
      _islandRemainingSlices = 0;
    } else if (_inIsland) {
      if (_islandRemainingSlices > 0) {
        final progress = 1.0 -
            (_islandRemainingSlices / math.max(1, _islandTotalSlices));
        // Taper top and bottom tips smoothly using sine arch.
        final taper = math.sin(progress * math.pi).clamp(0.38, 1.0).toDouble();
        final maxAvailableIslandW =
            channelWidth - (2.0 * kMinIslandSideClearance);
        final desiredW = math.min(_islandMaxWidth * taper, maxAvailableIslandW);

        if (desiredW >= 18.0) {
          final halfIsland = desiredW * 0.5;
          final minCenter = leftWallX + kMinIslandSideClearance + halfIsland;
          final maxCenter = rightWallX - kMinIslandSideClearance - halfIsland;
          if (minCenter <= maxCenter) {
            final mid = ((leftWallX + rightWallX) * 0.5 + _islandOffsetFromCenter)
                .clamp(minCenter, maxCenter)
                .toDouble();
            hasIsland = true;
            islandLeftX = mid - halfIsland;
            islandRightX = mid + halfIsland;
          }
        }
        _islandRemainingSlices--;
      } else {
        _inIsland = false;
        _islandCooldownSlices = 10 + _rng.nextInt(12);
      }
    } else {
      if (_islandCooldownSlices > 0) {
        _islandCooldownSlices--;
      } else if ((_lastFuelSliceIndex == 0 || (index - _lastFuelSliceIndex) >= 2) &&
          (_nextFuelSliceIndex - index).abs() >= 2 &&
          _rng.nextDouble() < 0.24) {
        _inIsland = true;
        _islandTotalSlices = 6 + _rng.nextInt(7); // 6..12 slices long
        _islandRemainingSlices = _islandTotalSlices - 1;
        _islandOffsetFromCenter = (_rng.nextDouble() * 16.0) - 8.0;
        _islandMaxWidth = 34.0 + _rng.nextDouble() * 26.0;

        final maxAvailableIslandW =
            channelWidth - (2.0 * kMinIslandSideClearance);
        final tipWidth = math.min(_islandMaxWidth * 0.45, maxAvailableIslandW);
        if (tipWidth >= 18.0) {
          final halfIsland = tipWidth * 0.5;
          final minCenter = leftWallX + kMinIslandSideClearance + halfIsland;
          final maxCenter = rightWallX - kMinIslandSideClearance - halfIsland;
          if (minCenter <= maxCenter) {
            final mid = ((leftWallX + rightWallX) * 0.5 + _islandOffsetFromCenter)
                .clamp(minCenter, maxCenter)
                .toDouble();
            hasIsland = true;
            islandLeftX = mid - halfIsland;
            islandRightX = mid + halfIsland;
          }
        }
      }
    }

    final slice = CanyonSlice(
      worldY: worldY,
      leftWallX: leftWallX,
      rightWallX: rightWallX,
      islandLeftX: islandLeftX,
      islandRightX: islandRightX,
      hasIsland: hasIsland,
      isBridgeZone: isBridgeZone,
      sector: sector,
    );
    _slices.add(slice);

    // Emit bridge spawn cleanly at exact sector boundary index.
    if (index > 0 && index % _slicesPerSector == 0) {
      final bridgeSector = index ~/ _slicesPerSector;
      _pendingSpawns.add(
        SpawnDescriptor(
          id: _nextSpawnId++,
          worldY: worldY,
          x: (leftWallX + rightWallX) * 0.5,
          kind: SpawnKind.bridge,
          facingRight: true,
          patrolMinX: leftWallX,
          patrolMaxX: rightWallX,
          bridgeWidth: rightWallX - leftWallX,
          sector: bridgeSector,
        ),
      );
      return;
    }

    // Emit guaranteed fuel depot inside open navigable water.
    if (index == _nextFuelSliceIndex) {
      _spawnFuelOnSlice(slice, prevSlice);
      _lastFuelSliceIndex = index;
      _nextFuelSliceIndex = _pickNextFuelSliceIndex(index);
      return;
    }

    // Emit rare agility/speed package (~once every 2-2.5 sectors).
    if (index >= _nextSpeedBoostSliceIndex &&
        !inOpeningSafeZone &&
        !isBridgeZone &&
        (index - _lastFuelSliceIndex).abs() >= 2 &&
        (_nextFuelSliceIndex - index).abs() >= 2) {
      _spawnSpeedBoostOnSlice(slice);
      _nextSpeedBoostSliceIndex = index + 185 + _rng.nextInt(85);
      return;
    }

    // Emit progressive enemies outside opening safe zone, bridges, and fuel buffers.
    final inEnemySafeZone = worldY > -kEnemySafeZoneHeight;
    final clearOfBridge = nearestBridge <= 0 || distToBridge > (_bridgeHalfBand + 1);
    final clearOfFuel = (index - _lastFuelSliceIndex).abs() >= 3 &&
        (_nextFuelSliceIndex - index).abs() >= 3;

    if (!inEnemySafeZone &&
        !isBridgeZone &&
        clearOfBridge &&
        clearOfFuel &&
        index >= _nextEnemySliceIndex) {
      _spawnEnemyOnSlice(slice);
      _nextEnemySliceIndex = index + _pickEnemySpacingSlices(sector);
    }
  }

  void _chooseNextWallTarget(int sector) {
    _wallPatternCountdown = 6 + _rng.nextInt(10);

    final minWidth = math.max(
      kMinChannelWidth + 14.0,
      152.0 - math.min(sector - 1, 5) * 7.0,
    );
    const maxWidth = 252.0;

    // Occasionally open up wide enough to invite scenic split-channel islands.
    if (_rng.nextDouble() < 0.34) {
      _targetWidth = 224.0 + _rng.nextDouble() * (maxWidth - 224.0);
    } else {
      _targetWidth = minWidth + _rng.nextDouble() * (205.0 - minWidth);
    }

    final halfW = _targetWidth * 0.5;
    final minCenter = _minBankMargin + halfW + 8.0;
    final maxCenter = kWorldWidth - _minBankMargin - halfW - 8.0;
    if (minCenter >= maxCenter) {
      _targetCenterX = kWorldWidth * 0.5;
    } else {
      _targetCenterX = minCenter + _rng.nextDouble() * (maxCenter - minCenter);
    }
  }

  ({double left, double right}) _clampBanks(double centerX, double width) {
    final safeWidth = width
        .clamp(kMinChannelWidth, kWorldWidth - 2.0 * _minBankMargin)
        .toDouble();
    final halfW = safeWidth * 0.5;
    final safeCenter = centerX
        .clamp(_minBankMargin + halfW, kWorldWidth - _minBankMargin - halfW)
        .toDouble();
    return (left: safeCenter - halfW, right: safeCenter + halfW);
  }

  void _spawnSpeedBoostOnSlice(CanyonSlice slice) {
    const margin = 22.0;
    double safeLeft;
    double safeRight;

    if (slice.hasIsland) {
      final leftBranchW = slice.islandLeftX - slice.leftWallX;
      final rightBranchW = slice.rightWallX - slice.islandRightX;
      if (leftBranchW >= rightBranchW) {
        safeLeft = slice.leftWallX + margin;
        safeRight = slice.islandLeftX - margin;
      } else {
        safeLeft = slice.islandRightX + margin;
        safeRight = slice.rightWallX - margin;
      }
    } else {
      safeLeft = slice.leftWallX + margin;
      safeRight = slice.rightWallX - margin;
    }

    final spawnX = safeRight <= safeLeft
        ? (safeLeft + safeRight) * 0.5
        : safeLeft + (_rng.nextDouble() * (safeRight - safeLeft));

    _pendingSpawns.add(
      SpawnDescriptor(
        id: _nextSpawnId++,
        worldY: slice.worldY - (kSliceHeight * 0.5),
        x: spawnX,
        kind: SpawnKind.speedBoost,
        facingRight: true,
        patrolMinX: safeLeft,
        patrolMaxX: safeRight,
        bridgeWidth: 0.0,
        sector: slice.sector,
      ),
    );
  }

  void _spawnFuelOnSlice(CanyonSlice slice, CanyonSlice? prevSlice) {
    // Fuel depot visual size is 32x46 -> require >= 20px horizontal clearance.
    const margin = 20.0;
    double safeLeft;
    double safeRight;

    final useIsland = slice.hasIsland || (prevSlice?.hasIsland ?? false);
    if (useIsland) {
      final useLeftBranch = _rng.nextBool();
      if (useLeftBranch) {
        final sliceL = slice.leftWallX + margin;
        final sliceR =
            (slice.hasIsland ? slice.islandLeftX : slice.rightWallX) - margin;
        if (prevSlice != null) {
          final prevL = prevSlice.leftWallX + margin;
          final prevR = (prevSlice.hasIsland
                  ? prevSlice.islandLeftX
                  : prevSlice.rightWallX) -
              margin;
          safeLeft = math.max(sliceL, prevL);
          safeRight = math.min(sliceR, prevR);
        } else {
          safeLeft = sliceL;
          safeRight = sliceR;
        }
      } else {
        final sliceL =
            (slice.hasIsland ? slice.islandRightX : slice.leftWallX) + margin;
        final sliceR = slice.rightWallX - margin;
        if (prevSlice != null) {
          final prevL = (prevSlice.hasIsland
                  ? prevSlice.islandRightX
                  : prevSlice.leftWallX) +
              margin;
          final prevR = prevSlice.rightWallX - margin;
          safeLeft = math.max(sliceL, prevL);
          safeRight = math.min(sliceR, prevR);
        } else {
          safeLeft = sliceL;
          safeRight = sliceR;
        }
      }
      if (safeLeft > safeRight) {
        // Fallback strictly to current slice's guaranteed >= 68px side channel.
        if (slice.hasIsland) {
          safeLeft = useLeftBranch
              ? slice.leftWallX + margin
              : slice.islandRightX + margin;
          safeRight = useLeftBranch
              ? slice.islandLeftX - margin
              : slice.rightWallX - margin;
        } else {
          safeLeft = slice.leftWallX + margin;
          safeRight = slice.rightWallX - margin;
        }
      }
    } else {
      safeLeft = slice.leftWallX + margin;
      safeRight = slice.rightWallX - margin;
      if (prevSlice != null) {
        final intersectedLeft =
            math.max(safeLeft, prevSlice.leftWallX + margin);
        final intersectedRight =
            math.min(safeRight, prevSlice.rightWallX - margin);
        if (intersectedLeft <= intersectedRight) {
          safeLeft = intersectedLeft;
          safeRight = intersectedRight;
        }
      }
    }

    final x = safeLeft >= safeRight
        ? (safeLeft + safeRight) * 0.5
        : safeLeft + _rng.nextDouble() * (safeRight - safeLeft);

    _pendingSpawns.add(
      SpawnDescriptor(
        id: _nextSpawnId++,
        worldY: slice.worldY - (kSliceHeight * 0.5),
        x: x,
        kind: SpawnKind.fuel,
        facingRight: true,
        patrolMinX: safeLeft,
        patrolMaxX: safeRight,
        bridgeWidth: 0.0,
        sector: slice.sector,
      ),
    );
  }

  void _spawnEnemyOnSlice(CanyonSlice slice) {
    final roll = _rng.nextDouble();
    final SpawnKind kind;
    if (slice.sector == 1) {
      kind = roll < 0.68 ? SpawnKind.boat : SpawnKind.chopper;
    } else if (slice.sector == 2) {
      if (roll < 0.42) {
        kind = SpawnKind.boat;
      } else if (roll < 0.78) {
        kind = SpawnKind.chopper;
      } else {
        kind = SpawnKind.striker;
      }
    } else {
      if (roll < 0.30) {
        kind = SpawnKind.boat;
      } else if (roll < 0.65) {
        kind = SpawnKind.chopper;
      } else {
        kind = SpawnKind.striker;
      }
    }

    final facingRight = _rng.nextBool();
    double patrolMinX;
    double patrolMaxX;
    double spawnX;

    if (kind == SpawnKind.striker) {
      patrolMinX = 24.0;
      patrolMaxX = kWorldWidth - 24.0;
      spawnX = facingRight ? patrolMinX + 8.0 : patrolMaxX - 8.0;
    } else if (kind == SpawnKind.boat && slice.hasIsland) {
      final useLeft = _rng.nextBool();
      final rawMin = useLeft ? slice.leftWallX + 24.0 : slice.islandRightX + 24.0;
      final rawMax = useLeft ? slice.islandLeftX - 24.0 : slice.rightWallX - 24.0;
      patrolMinX = math.min(rawMin, rawMax);
      patrolMaxX = math.max(rawMin, rawMax);
      spawnX = (patrolMinX + patrolMaxX) * 0.5;
    } else {
      const margin = 24.0;
      final rawMin = slice.leftWallX + margin;
      final rawMax = slice.rightWallX - margin;
      patrolMinX = math.min(rawMin, rawMax);
      patrolMaxX = math.max(rawMin, rawMax);
      spawnX = patrolMinX + _rng.nextDouble() * (patrolMaxX - patrolMinX);
    }

    _pendingSpawns.add(
      SpawnDescriptor(
        id: _nextSpawnId++,
        worldY: slice.worldY,
        x: spawnX,
        kind: kind,
        facingRight: facingRight,
        patrolMinX: patrolMinX,
        patrolMaxX: patrolMaxX,
        bridgeWidth: 0.0,
        sector: slice.sector,
      ),
    );
  }

  int _pickEnemySpacingSlices(int sector) {
    if (sector == 1) {
      return 7 + _rng.nextInt(5); // 7..11 slices
    }
    if (sector == 2) {
      return 6 + _rng.nextInt(4); // 6..9 slices
    }
    final minGap = math.max(4, 6 - ((sector - 2) ~/ 2));
    return minGap + _rng.nextInt(4);
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;
}
