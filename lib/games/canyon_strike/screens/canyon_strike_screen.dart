import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/sound_manager.dart';
import '../../../core/models/country_catalog.dart';
import '../../../core/models/score_entry.dart';
import '../../../core/network/leaderboard_api.dart';
import '../../../core/storage/local_score_repository.dart';
import '../../../core/theme/retro_theme.dart';
import '../../../hub/game_registry.dart';
import '../../../hub/screens/leaderboard_screen.dart';
import '../canyon_strike_config.dart';
import '../canyon_strike_game.dart';

/// Full-screen Flame gameplay host, retro HUD, ergonomic touch controls,
/// pause menu, and score-saving game-over overlay for Canyon Wing.
class CanyonStrikeScreen extends ConsumerStatefulWidget {
  const CanyonStrikeScreen({super.key});

  @override
  ConsumerState<CanyonStrikeScreen> createState() => _CanyonStrikeScreenState();
}

class _CanyonStrikeScreenState extends ConsumerState<CanyonStrikeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final CanyonStrikeGame _game;
  late final AnimationController _pulseController;
  late final TextEditingController _callsignController;

  int? _activeDragPointer;
  bool _scoreSaved = false;
  bool _savingScore = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);

    final settings = ref.read(playerSettingsProvider);
    _callsignController = TextEditingController(text: settings.playerCallsign);

    final soundManager = ref.read(soundManagerProvider);
    unawaited(soundManager.preload());

    final initialHighScore =
        ref.read(highScoreProvider(kCanyonStrikeGameId)).valueOrNull ?? 0;

    _game = CanyonStrikeGame(
      soundManager: soundManager,
      initialHighScore: initialHighScore,
      initialAutoFire: settings.autoFire,
      dragSensitivity: settings.dragSensitivity,
      onExitRequested: () {
        if (mounted) {
          Navigator.of(context).maybePop();
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_game.phase == GamePhase.playing) {
        _game.pauseGame();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _game.pauseEngine();
    _game.hudState.dispose();
    _pulseController.dispose();
    _callsignController.dispose();
    super.dispose();
  }

  Future<void> _saveScore(CanyonHudState hud) async {
    if (_scoreSaved || _savingScore) return;
    setState(() {
      _savingScore = true;
    });

    final sound = ref.read(soundManagerProvider);
    sound.playClick();

    final trimmed = _callsignController.text.trim().toUpperCase();
    final callsign = trimmed.isEmpty ? 'ACE' : trimmed;
    final settings = ref.read(playerSettingsProvider);
    final countryCode = normalizeCountryCode(settings.countryCode);
    final repository = ref.read(localScoreRepositoryProvider);
    final playerId = await repository.getOrCreatePlayerId();

    final entry = ScoreEntry(
      gameId: kCanyonStrikeGameId,
      playerName: callsign,
      score: hud.score,
      sector: hud.sector,
      achievedAt: DateTime.now().toUtc(),
      countryCode: countryCode,
      playerId: playerId,
      synced: false,
    );

    await repository.saveScore(entry);
    unawaited(
      ref.read(playerSettingsProvider.notifier).setPlayerCallsign(callsign),
    );

    var syncedToCloud = false;
    final config = ref.read(leaderboardConfigProvider);
    if (config.isCloudReady) {
      try {
        await ref.read(leaderboardApiClientProvider).submitScore(entry);
        await repository.markScoreSynced(entry);
        syncedToCloud = true;
      } catch (_) {
        syncedToCloud = false;
      }
    }

    ref.invalidate(highScoreProvider(kCanyonStrikeGameId));
    ref.invalidate(gameScoresProvider(kCanyonStrikeGameId));
    ref.invalidate(leaderboardPageProvider);

    if (!mounted) return;
    setState(() {
      _savingScore = false;
      _scoreSaved = true;
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            syncedToCloud
                ? '$callsign (${countryFlagFromCode(countryCode)} $countryCode) • ${hud.score} puan buluta kaydedildi!'
                : '$callsign (${countryFlagFromCode(countryCode)} $countryCode) • ${hud.score} puan yerel tabloya kaydedildi!',
          ),
        ),
      );
  }

  Future<void> _restartRun() async {
    ref.read(soundManagerProvider).playClick();
    setState(() {
      _scoreSaved = false;
      _savingScore = false;
      _activeDragPointer = null;
    });
    await _game.restartGame();
  }

  Future<void> _openLeaderboard() async {
    ref.read(soundManagerProvider).playClick();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const LeaderboardScreen(gameId: kCanyonStrikeGameId),
      ),
    );
  }

  void _exitToHub() {
    ref.read(soundManagerProvider).playClick();
    _game.pauseEngine();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Keep live settings synchronized with the running Flame game.
    ref.listen<PlayerSettings>(playerSettingsProvider, (_, next) {
      _game.syncSettings(
        sfxEnabled: next.sfxEnabled,
        autoFire: next.autoFire,
        dragSensitivity: next.dragSensitivity,
      );
    });

    // Hydrate high score if async load finishes after initState.
    ref.listen<AsyncValue<int>>(
      highScoreProvider(kCanyonStrikeGameId),
      (_, next) {
        final loaded = next.valueOrNull;
        if (loaded != null) {
          _game.updateInitialHighScore(loaded);
        }
      },
    );

    return ValueListenableBuilder<CanyonHudState>(
      valueListenable: _game.hudState,
      builder: (context, hud, _) {
        return PopScope(
          canPop: hud.phase != GamePhase.playing,
          onPopInvokedWithResult: (bool didPop, Object? _) {
            if (!didPop && _game.phase == GamePhase.playing) {
              _game.pauseGame();
            }
          },
          child: Scaffold(
            backgroundColor: RetroColors.background,
            resizeToAvoidBottomInset: true,
            body: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Flame viewport with exact virtual-scale 1:1 touch drag steering.
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = math.min(
                      constraints.maxWidth / kWorldWidth,
                      constraints.maxHeight / kWorldHeight,
                    );
                    final safeScale = scale > 0.01 ? scale : 1.0;

                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (event) {
                        if (hud.phase != GamePhase.playing) return;
                        _activeDragPointer ??= event.pointer;
                      },
                      onPointerMove: (event) {
                        if (hud.phase != GamePhase.playing) return;
                        if (event.pointer != _activeDragPointer) return;
                        final worldDx = event.delta.dx / safeScale;
                        _game.applyHorizontalDrag(worldDx);
                      },
                      onPointerUp: (event) {
                        if (event.pointer == _activeDragPointer) {
                          _activeDragPointer = null;
                        }
                      },
                      onPointerCancel: (event) {
                        if (event.pointer == _activeDragPointer) {
                          _activeDragPointer = null;
                        }
                      },
                      child: GameWidget<CanyonStrikeGame>(game: _game),
                    );
                  },
                ),

                // 2. Top retro HUD bar (score, high score, sector, lives, fuel, pause).
                SafeArea(
                  child: Column(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                        child: _RetroTopHud(
                          hud: hud,
                          pulseAnimation: _pulseController,
                          onPause: () {
                            ref.read(soundManagerProvider).playClick();
                            _game.pauseGame();
                          },
                        ),
                      ),
                      const Spacer(),
                      // 3. Bottom compact ergonomic touch control bar.
                      if (hud.phase == GamePhase.playing)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                          child: _BottomTouchControls(
                            hud: hud,
                            onSpeedSelected: (mode) {
                              ref.read(soundManagerProvider).playClick();
                              _game.setThrottle(mode);
                            },
                            onToggleAutoFire: () {
                              ref.read(soundManagerProvider).playClick();
                              final nextAuto = !hud.autoFire;
                              _game.syncSettings(autoFire: nextAuto);
                              unawaited(
                                ref
                                    .read(playerSettingsProvider.notifier)
                                    .setAutoFire(nextAuto),
                              );
                            },
                            onManualFireChanged: _game.setManualFiring,
                          ),
                        ),
                    ],
                  ),
                ),

                // 4. Pause Overlay.
                if (hud.phase == GamePhase.paused)
                  _PauseOverlay(
                    hud: hud,
                    onResume: () {
                      ref.read(soundManagerProvider).playClick();
                      _game.resumeGame();
                    },
                    onToggleSfx: (enabled) {
                      _game.syncSettings(sfxEnabled: enabled);
                      unawaited(
                        ref
                            .read(playerSettingsProvider.notifier)
                            .setSfxEnabled(enabled),
                      );
                      if (enabled) {
                        ref.read(soundManagerProvider).playClick();
                      }
                    },
                    onToggleAutoFire: (enabled) {
                      ref.read(soundManagerProvider).playClick();
                      _game.syncSettings(autoFire: enabled);
                      unawaited(
                        ref
                            .read(playerSettingsProvider.notifier)
                            .setAutoFire(enabled),
                      );
                    },
                    onRestart: _restartRun,
                    onMainMenu: _exitToHub,
                  ),

                // 5. Game Over Overlay.
                if (hud.phase == GamePhase.gameOver)
                  _GameOverOverlay(
                    hud: hud,
                    countryCode: ref.watch(playerSettingsProvider).countryCode,
                    pulseAnimation: _pulseController,
                    callsignController: _callsignController,
                    scoreSaved: _scoreSaved,
                    savingScore: _savingScore,
                    onSaveScore: () => _saveScore(hud),
                    onPlayAgain: _restartRun,
                    onLeaderboard: _openLeaderboard,
                    onMainMenu: _exitToHub,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RetroTopHud extends StatelessWidget {
  const _RetroTopHud({
    required this.hud,
    required this.pulseAnimation,
    required this.onPause,
  });

  final CanyonHudState hud;
  final Animation<double> pulseAnimation;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final fuelRatio = (hud.fuel / kMaxFuel).clamp(0.0, 1.0).toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(9, 16, 30, 0.84),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hud.isFuelLow
              ? const Color.fromRGBO(239, 68, 68, 0.72)
              : const Color.fromRGBO(36, 53, 89, 0.90),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              // Score & Best stack.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Text(
                          'SKOR ',
                          style: TextStyle(
                            color: RetroColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            '${hud.score}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: RetroColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'REKOR ${hud.highScore}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: RetroColors.amberGlow,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),

              // Sector pill.
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(34, 211, 238, 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color.fromRGBO(34, 211, 238, 0.55),
                  ),
                ),
                child: Text(
                  'S${hud.sector}',
                  style: const TextStyle(
                    color: RetroColors.neonCyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Lives icon row.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List<Widget>.generate(
                  math.max(0, hud.lives),
                  (_) => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 1.5),
                    child: Icon(
                      Icons.airplanemode_active_rounded,
                      size: 16,
                      color: RetroColors.amberGold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Pause button.
              SizedBox(
                width: 34,
                height: 34,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'Duraklat',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color.fromRGBO(24, 37, 66, 0.90),
                    foregroundColor: RetroColors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                      side: const BorderSide(color: RetroColors.borderSubtle),
                    ),
                  ),
                  icon: const Icon(Icons.pause_rounded, size: 20),
                  onPressed: onPause,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),

          // Animated Fuel Gauge row.
          AnimatedBuilder(
            animation: pulseAnimation,
            builder: (context, _) {
              final pulse = pulseAnimation.value;
              final Color barColor;
              if (hud.isRefueling) {
                barColor = RetroColors.neonCyan;
              } else if (hud.fuel > 40.0) {
                barColor = RetroColors.emeraldFuel;
              } else if (hud.fuel >= kLowFuelThreshold) {
                barColor = RetroColors.amberGold;
              } else {
                barColor = Color.lerp(
                  RetroColors.crimsonAlert,
                  const Color(0xFFFCA5A5),
                  pulse,
                )!;
              }

              return Row(
                children: <Widget>[
                  Icon(
                    Icons.local_gas_station_rounded,
                    size: 14,
                    color: barColor,
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'E',
                    style: TextStyle(
                      color: RetroColors.crimsonAlert,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Container(
                      height: 12,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: RetroColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: hud.isRefueling
                              ? RetroColors.neonCyan
                              : RetroColors.borderSubtle,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: List<Widget>.generate(12, (index) {
                          final threshold = (index + 1) / 12.0;
                          final filled = fuelRatio >= (threshold - 0.04);
                          final Color cellColor;
                          if (!filled) {
                            cellColor = const Color.fromRGBO(15, 23, 42, 0.85);
                          } else if (hud.isRefueling) {
                            cellColor = RetroColors.neonCyan;
                          } else if (index < 3) {
                            cellColor = hud.isFuelLow
                                ? barColor
                                : RetroColors.crimsonAlert;
                          } else if (index < 6) {
                            cellColor = RetroColors.amberGold;
                          } else {
                            cellColor = RetroColors.emeraldFuel;
                          }
                          return Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: cellColor,
                                borderRadius: BorderRadius.circular(1),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'F',
                    style: TextStyle(
                      color: RetroColors.emeraldFuel,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (hud.isRefueling) ...<Widget>[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(34, 211, 238, 0.22),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: RetroColors.neonCyan),
                      ),
                      child: const Text(
                        'İKMAL',
                        style: TextStyle(
                          color: RetroColors.neonCyan,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ] else if (hud.isFuelLow) ...<Widget>[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Color.fromRGBO(
                          239,
                          68,
                          68,
                          0.20 + (0.28 * pulse),
                        ),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: RetroColors.crimsonAlert),
                      ),
                      child: const Text(
                        'DÜŞÜK YAKIT',
                        style: TextStyle(
                          color: Color(0xFFFECACA),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ] else ...<Widget>[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 34,
                      child: Text(
                        '${hud.fuel.round()}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: RetroColors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BottomTouchControls extends StatefulWidget {
  const _BottomTouchControls({
    required this.hud,
    required this.onSpeedSelected,
    required this.onToggleAutoFire,
    required this.onManualFireChanged,
  });

  final CanyonHudState hud;
  final ValueChanged<SpeedMode> onSpeedSelected;
  final VoidCallback onToggleAutoFire;
  final ValueChanged<bool> onManualFireChanged;

  @override
  State<_BottomTouchControls> createState() => _BottomTouchControlsState();
}

class _BottomTouchControlsState extends State<_BottomTouchControls> {
  bool _fireHeld = false;

  void _setFireHeld(bool held) {
    if (_fireHeld == held) return;
    setState(() {
      _fireHeld = held;
    });
    widget.onManualFireChanged(held);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(9, 16, 30, 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color.fromRGBO(36, 53, 89, 0.85),
          width: 1.1,
        ),
      ),
      child: Row(
        children: <Widget>[
          // Speed mode selector pills.
          Expanded(
            child: Row(
              children: <Widget>[
                for (final mode in SpeedMode.values) ...<Widget>[
                  Expanded(
                    child: _SpeedPillButton(
                      label: mode.label,
                      selected: widget.hud.speedMode == mode,
                      isBoost: mode == SpeedMode.boost,
                      onTap: () => widget.onSpeedSelected(mode),
                    ),
                  ),
                  if (mode != SpeedMode.boost) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Compact OTO auto-fire toggle badge.
          GestureDetector(
            onTap: widget.onToggleAutoFire,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: widget.hud.autoFire
                    ? const Color.fromRGBO(34, 211, 238, 0.20)
                    : RetroColors.surfaceContainer,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: widget.hud.autoFire
                      ? RetroColors.neonCyan
                      : RetroColors.borderSubtle,
                  width: 1.2,
                ),
              ),
              child: Text(
                'OTO',
                style: TextStyle(
                  color: widget.hud.autoFire
                      ? RetroColors.neonCyan
                      : RetroColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
          const SizedBox(width: 7),

          // Press-and-hold tactical fire button.
          Listener(
            onPointerDown: (_) => _setFireHeld(true),
            onPointerUp: (_) => _setFireHeld(false),
            onPointerCancel: (_) => _setFireHeld(false),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: _fireHeld
                    ? RetroColors.amberGlow
                    : const Color.fromRGBO(245, 158, 11, 0.22),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: RetroColors.amberGold,
                  width: 1.4,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.bolt_rounded,
                    size: 16,
                    color: _fireHeld
                        ? RetroColors.background
                        : RetroColors.amberGlow,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    'ATEŞ',
                    style: TextStyle(
                      color: _fireHeld
                          ? RetroColors.background
                          : RetroColors.amberGlow,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedPillButton extends StatelessWidget {
  const _SpeedPillButton({
    required this.label,
    required this.selected,
    required this.isBoost,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isBoost;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = isBoost ? RetroColors.amberGold : RetroColors.neonCyan;
    final fill = selected
        ? (isBoost
            ? const Color.fromRGBO(245, 158, 11, 0.26)
            : const Color.fromRGBO(34, 211, 238, 0.22))
        : RetroColors.surfaceContainer;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? accent : RetroColors.borderSubtle,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? accent : RetroColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.hud,
    required this.onResume,
    required this.onToggleSfx,
    required this.onToggleAutoFire,
    required this.onRestart,
    required this.onMainMenu,
  });

  final CanyonHudState hud;
  final VoidCallback onResume;
  final ValueChanged<bool> onToggleSfx;
  final ValueChanged<bool> onToggleAutoFire;
  final VoidCallback onRestart;
  final VoidCallback onMainMenu;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color.fromRGBO(5, 10, 22, 0.78),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: RetroTheme.panelDecoration(
                  borderColor: RetroColors.neonCyan.withAlpha(140),
                  backgroundColor: RetroColors.surface,
                  radius: 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.pause_circle_filled_rounded,
                          color: RetroColors.neonCyan,
                          size: 24,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'DURAKLATILDI',
                          style: TextStyle(
                            color: RetroColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sektör ${hud.sector} • Skor ${hud.score}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: RetroColors.amberGlow,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onResume,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('DEVAM ET'),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: RetroColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RetroColors.borderSubtle),
                      ),
                      child: Column(
                        children: <Widget>[
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Ses Efektleri (SFX)',
                              style: TextStyle(
                                color: RetroColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            value: hud.sfxEnabled,
                            onChanged: onToggleSfx,
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Otomatik Ateş',
                              style: TextStyle(
                                color: RetroColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            value: hud.autoFire,
                            onChanged: onToggleAutoFire,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: onRestart,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('YENİDEN BAŞLA'),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: onMainMenu,
                      icon: const Icon(Icons.home_rounded, size: 18),
                      label: const Text('ANA MENÜ'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameOverOverlay extends StatelessWidget {
  const _GameOverOverlay({
    required this.hud,
    required this.countryCode,
    required this.pulseAnimation,
    required this.callsignController,
    required this.scoreSaved,
    required this.savingScore,
    required this.onSaveScore,
    required this.onPlayAgain,
    required this.onLeaderboard,
    required this.onMainMenu,
  });

  final CanyonHudState hud;
  final String countryCode;
  final Animation<double> pulseAnimation;
  final TextEditingController callsignController;
  final bool scoreSaved;
  final bool savingScore;
  final VoidCallback onSaveScore;
  final VoidCallback onPlayAgain;
  final VoidCallback onLeaderboard;
  final VoidCallback onMainMenu;

  @override
  Widget build(BuildContext context) {
    final showRecordBadge = hud.isNewHighScore && hud.score > 0;

    return ColoredBox(
      color: const Color.fromRGBO(5, 10, 22, 0.84),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: RetroTheme.panelDecoration(
                  borderColor: showRecordBadge
                      ? RetroColors.amberGold
                      : RetroColors.crimsonAlert.withAlpha(170),
                  backgroundColor: RetroColors.surface,
                  radius: 22,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'GÖREV SONA ERDİ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RetroColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.3,
                      ),
                    ),
                    if (showRecordBadge) ...<Widget>[
                      const SizedBox(height: 10),
                      AnimatedBuilder(
                        animation: pulseAnimation,
                        builder: (context, _) {
                          final scale = 0.97 + (0.05 * pulseAnimation.value);
                          return Transform.scale(
                            scale: scale,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color.fromRGBO(
                                    245,
                                    158,
                                    11,
                                    0.22,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: RetroColors.amberGold,
                                    width: 1.4,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.emoji_events_rounded,
                                      size: 16,
                                      color: RetroColors.amberGlow,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'YENİ REKOR!',
                                      style: TextStyle(
                                        color: RetroColors.amberGlow,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Final score & reached sector summary cards.
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _StatCard(
                            label: 'FİNAL SKOR',
                            value: '${hud.score}',
                            accent: RetroColors.amberGlow,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'ULAŞILAN SEKTÖR',
                            value: 'SEKTÖR ${hud.sector}',
                            accent: RetroColors.neonCyan,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Pilot callsign input, country badge & Save Score CTA.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: callsignController,
                            enabled: !scoreSaved && !savingScore,
                            maxLength: 12,
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: <TextInputFormatter>[
                              LengthLimitingTextInputFormatter(12),
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9 _\-]'),
                              ),
                              _UpperCaseTextFormatter(),
                            ],
                            style: const TextStyle(
                              color: RetroColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                            decoration: InputDecoration(
                              labelText: 'PİLOT ÇAĞRI ADI',
                              labelStyle: const TextStyle(
                                color: RetroColors.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              hintText: 'ACE',
                              hintStyle:
                                  const TextStyle(color: RetroColors.textMuted),
                              counterStyle: const TextStyle(
                                color: RetroColors.textMuted,
                                fontSize: 11,
                              ),
                              filled: true,
                              fillColor: RetroColors.surfaceContainer,
                              prefixIcon: const Icon(
                                Icons.badge_rounded,
                                color: RetroColors.neonCyan,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: RetroColors.borderSubtle,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: RetroColors.borderSubtle,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: RetroColors.neonCyan,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: RetroColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color.fromRGBO(34, 211, 238, 0.45),
                            ),
                          ),
                          child: Text(
                            '${countryFlagFromCode(countryCode)} ${normalizeCountryCode(countryCode)}',
                            style: const TextStyle(
                              color: RetroColors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed:
                          (scoreSaved || savingScore) ? null : onSaveScore,
                      style: scoreSaved
                          ? FilledButton.styleFrom(
                              backgroundColor: RetroColors.emeraldFuel,
                              foregroundColor: RetroColors.background,
                              disabledBackgroundColor:
                                  const Color.fromRGBO(16, 185, 129, 0.25),
                              disabledForegroundColor: RetroColors.emeraldFuel,
                            )
                          : null,
                      icon: Icon(
                        scoreSaved
                            ? Icons.check_circle_rounded
                            : Icons.save_rounded,
                        size: 18,
                      ),
                      label: Text(
                        scoreSaved
                            ? 'SKOR KAYDEDİLDİ'
                            : (savingScore ? 'KAYDEDİLİYOR...' : 'SKORU KAYDET'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),

                    FilledButton.icon(
                      onPressed: onPlayAgain,
                      style: FilledButton.styleFrom(
                        backgroundColor: RetroColors.neonCyan,
                        foregroundColor: RetroColors.background,
                      ),
                      icon: const Icon(Icons.replay_rounded, size: 19),
                      label: const Text('TEKRAR OYNA'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onLeaderboard,
                            icon: const Icon(
                              Icons.leaderboard_rounded,
                              size: 17,
                            ),
                            label: const Text(
                              'SKOR TABLOSU',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onMainMenu,
                            icon: const Icon(Icons.home_rounded, size: 17),
                            label: const Text(
                              'ANA MENÜ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: RetroColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RetroColors.borderSubtle),
      ),
      child: Column(
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: RetroColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
