import 'dart:async';

import 'package:canyon_strike/games/canyon_strike/screens/canyon_strike_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/sound_manager.dart';
import '../../core/models/country_catalog.dart';
import '../../core/models/game_entry.dart';
import '../../core/models/pilot_profile.dart';
import '../../core/storage/local_score_repository.dart';
import '../../core/theme/retro_theme.dart';
import '../game_registry.dart';
import '../widgets/game_card_art.dart';
import '../widgets/pilot_avatar.dart';
import 'leaderboard_screen.dart';

/// Main Material 3 retro-modern arcade launcher screen for Tanga Retro Hub.
class HubHomeScreen extends ConsumerWidget {
  const HubHomeScreen({super.key});

  Future<void> _launchCanyonWing(BuildContext context, WidgetRef ref) async {
    ref.read(soundManagerProvider).playClick();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CanyonStrikeScreen(),
      ),
    );
    ref.invalidate(highScoreProvider(kCanyonStrikeGameId));
    ref.invalidate(gameScoresProvider(kCanyonStrikeGameId));
  }

  Future<void> _openLeaderboard(BuildContext context, WidgetRef ref) async {
    ref.read(soundManagerProvider).playClick();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const LeaderboardScreen(),
      ),
    );
    ref.invalidate(highScoreProvider(kCanyonStrikeGameId));
  }

  void _openSettingsSheet(BuildContext context, WidgetRef ref) {
    ref.read(soundManagerProvider).playClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RetroColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: RetroColors.borderSubtle, width: 1.2),
      ),
      builder: (_) => const _HubSettingsSheet(),
    );
  }

  void _openAboutDialog(BuildContext context, WidgetRef ref) {
    ref.read(soundManagerProvider).playClick();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: RetroColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: RetroColors.borderSubtle, width: 1.2),
          ),
          title: const Row(
            children: <Widget>[
              HubLogoEmblem(size: 38),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'TANGA RETRO HUB',
                      style: TextStyle(
                        color: RetroColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      'Sürüm 1.0.0 • Modüler Arcade Merkezi',
                      style: TextStyle(
                        color: RetroColors.neonCyan,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Flutter 3 & Flame 60 FPS oyun motoru üzerine inşa edilmiş yeni nesil retro arcade oyun platformu.',
                  style: TextStyle(
                    color: RetroColors.textSecondary,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: RetroColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: RetroColors.borderSubtle),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'MİMARİ ÖZELLİKLER',
                        style: TextStyle(
                          color: RetroColors.amberGlow,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '• %100 Prosedürel Vektör/Piksel Sanat & PCM Ses\n'
                        '• Riverpod Reaktif Durum ve Yerel Skor Havuzu\n'
                        '• Oracle Cloud JWT + HMAC-SHA256 Liderlik İstemcisi',
                        style: TextStyle(
                          color: RetroColors.textSecondary,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color.fromRGBO(245, 158, 11, 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color.fromRGBO(245, 158, 11, 0.55),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: RetroColors.amberGold,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Created by Özgür Erbulan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RetroColors.amberGlow,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () {
                ref.read(soundManagerProvider).playClick();
                Navigator.of(dialogContext).pop();
              },
              child: const Text('TAMAM'),
            ),
          ],
        );
      },
    );
  }

  void _onUpcomingGameTap(
    BuildContext context,
    WidgetRef ref,
    RetroGameEntry game,
  ) {
    ref.read(soundManagerProvider).playClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Row(
            children: <Widget>[
              Icon(
                Icons.rocket_launch_rounded,
                color: game.accentColor,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${game.title} (${game.subtitle}) yakında Tanga Retro Hub\'da!',
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flagship = findGameById(kCanyonStrikeGameId) ?? kRetroGames.first;
    final upcomingGames =
        kRetroGames.where((game) => !game.isPlayable).toList(growable: false);
    final highScoreAsync = ref.watch(highScoreProvider(kCanyonStrikeGameId));
    final highScore = highScoreAsync.valueOrNull ?? 0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: <Widget>[
            HubLogoEmblem(size: 38),
            SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'TANGA RETRO HUB',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: RetroColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    'ARCADE COMMAND DECK',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: RetroColors.neonCyan,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Liderlik Tablosu',
            icon: const Icon(Icons.leaderboard_rounded),
            color: RetroColors.amberGlow,
            onPressed: () => _openLeaderboard(context, ref),
          ),
          IconButton(
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_rounded),
            color: RetroColors.textSecondary,
            onPressed: () => _openSettingsSheet(context, ref),
          ),
          IconButton(
            tooltip: 'Hakkında',
            icon: const Icon(Icons.info_outline_rounded),
            color: RetroColors.neonCyan,
            onPressed: () => _openAboutDialog(context, ref),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _PilotProfileCard(
                settings: ref.watch(playerSettingsProvider),
                onEdit: () => _openSettingsSheet(context, ref),
              ),
              const SizedBox(height: 14),
              _FlagshipHeroCard(
                game: flagship,
                highScore: highScore,
                onPlay: () => _launchCanyonWing(context, ref),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.grid_view_rounded,
                    size: 18,
                    color: RetroColors.neonCyan,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'OYUN EVRENİ',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: RetroColors.textPrimary,
                          letterSpacing: 1.2,
                        ),
                  ),
                  const Spacer(),
                  Text(
                    '${kRetroGames.length} MODÜL',
                    style: const TextStyle(
                      color: RetroColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final useTwoColumns = constraints.maxWidth >= 330;
                  if (!useTwoColumns) {
                    return Column(
                      children: <Widget>[
                        for (var i = 0; i < upcomingGames.length; i++) ...<Widget>[
                          _UpcomingGameCard(
                            game: upcomingGames[i],
                            onTap: () => _onUpcomingGameTap(
                              context,
                              ref,
                              upcomingGames[i],
                            ),
                          ),
                          if (i < upcomingGames.length - 1)
                            const SizedBox(height: 12),
                        ],
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (var i = 0; i < upcomingGames.length; i++) ...<Widget>[
                        Expanded(
                          child: _UpcomingGameCard(
                            game: upcomingGames[i],
                            onTap: () => _onUpcomingGameTap(
                              context,
                              ref,
                              upcomingGames[i],
                            ),
                          ),
                        ),
                        if (i < upcomingGames.length - 1)
                          const SizedBox(width: 12),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'Created by Özgür Erbulan',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: RetroColors.textMuted,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlagshipHeroCard extends StatelessWidget {
  const _FlagshipHeroCard({
    required this.game,
    required this.highScore,
    required this.onPlay,
  });

  final RetroGameEntry game;
  final int highScore;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: RetroTheme.panelDecoration(
        borderColor: const Color.fromRGBO(245, 158, 11, 0.55),
        backgroundColor: RetroColors.surface,
        radius: 20,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPlay,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GameCardBanner(
                  gameId: game.id,
                  height: 136,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  overlay: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(9, 16, 30, 0.82),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: RetroColors.neonCyan,
                              width: 1,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.bolt_rounded,
                                size: 13,
                                color: RetroColors.neonCyan,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'SEKTÖR OPERASYONU',
                                style: TextStyle(
                                  color: RetroColors.neonCyan,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(9, 16, 30, 0.86),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: RetroColors.amberGold,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.emoji_events_rounded,
                                size: 13,
                                color: RetroColors.amberGlow,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'REKOR: $highScore',
                                style: const TextStyle(
                                  color: RetroColors.amberGlow,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            game.title,
                            style: const TextStyle(
                              color: RetroColors.textPrimary,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${game.subtitle} • Dikey Kanyon Akını',
                            style: const TextStyle(
                              color: RetroColors.amberGlow,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: onPlay,
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: Text(game.badgeLabel),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  game.tagline,
                  style: const TextStyle(
                    color: RetroColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpcomingGameCard extends StatelessWidget {
  const _UpcomingGameCard({
    required this.game,
    required this.onTap,
  });

  final RetroGameEntry game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: RetroTheme.panelDecoration(
        borderColor: RetroColors.borderSubtle,
        backgroundColor: RetroColors.surface,
        radius: 16,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GameCardBanner(
                  gameId: game.id,
                  height: 86,
                  borderRadius: const BorderRadius.all(Radius.circular(11)),
                  overlay: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color.fromRGBO(9, 16, 30, 0.85),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: game.accentColor.withAlpha(180),
                          ),
                        ),
                        child: Text(
                          game.badgeLabel,
                          style: TextStyle(
                            color: game.accentColor,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  game.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RetroColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  game.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: game.secondaryColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  game.tagline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RetroColors.textMuted,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PilotProfileCard extends StatelessWidget {
  const _PilotProfileCard({
    required this.settings,
    required this.onEdit,
  });

  final PlayerSettings settings;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final rank = rankForSector(settings.bestSector);
    final nextRank = nextRankForSector(settings.bestSector);
    final progress = rankProgressForSector(settings.bestSector);
    final country = normalizeCountryCode(settings.countryCode);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: RetroTheme.panelDecoration(
        borderColor: rank.accentColor.withAlpha(110),
        backgroundColor: RetroColors.surface,
        radius: 16,
      ),
      child: Row(
        children: <Widget>[
          PilotAvatarWidget(avatarId: settings.avatarId, size: 50),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        settings.playerCallsign,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: RetroColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${countryFlagFromCode(country)} $country',
                      style: const TextStyle(
                        color: RetroColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    PilotRankBadge(rank: rank, compact: true),
                    Text(
                      'En Yüksek: S${settings.bestSector}',
                      style: const TextStyle(
                        color: RetroColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    value: progress,
                    backgroundColor: RetroColors.surfaceHighlight,
                    valueColor: AlwaysStoppedAnimation<Color>(rank.accentColor),
                  ),
                ),
                if (nextRank != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    'Sonraki rütbe: ${nextRank.titleTr} (S${nextRank.minSector})',
                    style: const TextStyle(
                      color: RetroColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Profili Düzenle',
            icon: const Icon(Icons.edit_rounded, size: 20),
            color: RetroColors.neonCyan,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

class _HubSettingsSheet extends ConsumerStatefulWidget {
  const _HubSettingsSheet();

  @override
  ConsumerState<_HubSettingsSheet> createState() => _HubSettingsSheetState();
}

class _HubSettingsSheetState extends ConsumerState<_HubSettingsSheet> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(playerSettingsProvider).playerCallsign;
    _nameController = TextEditingController(text: initial);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _commitCallsign(String raw) {
    final cleaned = raw.trim().toUpperCase();
    final target = cleaned.isEmpty ? 'ACE' : cleaned;
    unawaited(
      ref.read(playerSettingsProvider.notifier).setPlayerCallsign(target),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(playerSettingsProvider);
    final notifier = ref.read(playerSettingsProvider.notifier);
    final clampedSensitivity =
        settings.dragSensitivity.clamp(0.7, 1.8).toDouble();
    final currentRank = rankForSector(settings.bestSector);
    final nextRank = nextRankForSector(settings.bestSector);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: RetroColors.borderSubtle,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.tune_rounded,
                  color: RetroColors.amberGold,
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'PİLOT & SİSTEM AYARLARI',
                    style: TextStyle(
                      color: RetroColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Kapat',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _commitCallsign(_nameController.text);
                    ref.read(soundManagerProvider).playClick();
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Nickname field (auto-saved & used directly on Game Over).
            const Text(
              'Pilot Takma Adı',
              style: TextStyle(
                color: RetroColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              maxLength: 12,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(12),
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 _\-]')),
                _UpperCaseFormatter(),
              ],
              style: const TextStyle(
                color: RetroColors.textPrimary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: RetroColors.surfaceContainer,
                prefixIcon: const Icon(
                  Icons.badge_rounded,
                  color: RetroColors.neonCyan,
                ),
                hintText: 'ACE',
                hintStyle: const TextStyle(color: RetroColors.textMuted),
                counterStyle: const TextStyle(
                  color: RetroColors.textMuted,
                  fontSize: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: RetroColors.borderSubtle),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: RetroColors.borderSubtle),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: RetroColors.neonCyan,
                    width: 1.5,
                  ),
                ),
              ),
              onChanged: _commitCallsign,
              onSubmitted: _commitCallsign,
            ),
            const SizedBox(height: 6),

            // Rank summary banner.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: RetroColors.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: currentRank.accentColor.withAlpha(110)),
              ),
              child: Row(
                children: <Widget>[
                  PilotRankBadge(rank: currentRank),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      nextRank != null
                          ? 'En yüksek: S${settings.bestSector} • Hedef: S${nextRank.minSector}'
                          : 'Maksimum rütbeye ulaşıldı! (S${settings.bestSector})',
                      style: const TextStyle(
                        color: RetroColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 8 retro pixel avatars (4 starter + 4 prestige unlockables).
            const Text(
              'Pilot Avatarı',
              style: TextStyle(
                color: RetroColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'İleri sektörlere ulaştıkça özel prestij avatarlarının kilidi açılır.',
              style: TextStyle(
                color: RetroColors.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: kPilotAvatars.map((avatar) {
                final unlocked = isAvatarUnlocked(avatar, settings.bestSector);
                final selected = settings.avatarId == avatar.id;
                return GestureDetector(
                  onTap: () {
                    ref.read(soundManagerProvider).playClick();
                    if (!unlocked) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            duration: const Duration(seconds: 2),
                            content: Text(
                              '${avatar.nameTr} avatarı için Sektör ${avatar.minSector} seviyesine ulaşın.',
                            ),
                          ),
                        );
                      return;
                    }
                    unawaited(notifier.setAvatarId(avatar.id));
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      PilotAvatarWidget(
                        avatarId: avatar.id,
                        size: 52,
                        locked: !unlocked,
                        selected: selected,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        unlocked ? avatar.nameTr.split(' ').first : 'S${avatar.minSector}',
                        style: TextStyle(
                          color: selected
                              ? RetroColors.amberGlow
                              : (unlocked
                                  ? RetroColors.textSecondary
                                  : RetroColors.textMuted),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(growable: false),
            ),
            const Divider(height: 22),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Ses Efektleri (SFX)',
                style: TextStyle(
                  color: RetroColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'Arcade silah, patlama, yakıt ve arayüz sesleri',
                style: TextStyle(
                  color: RetroColors.textMuted,
                  fontSize: 12,
                ),
              ),
              value: settings.sfxEnabled,
              onChanged: (enabled) async {
                await notifier.setSfxEnabled(enabled);
                if (enabled) {
                  ref.read(soundManagerProvider).playClick();
                }
              },
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(
                  'Dokunmatik Sürükleme Hassasiyeti',
                  style: TextStyle(
                    color: RetroColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: RetroColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: RetroColors.borderSubtle),
                  ),
                  child: Text(
                    '${clampedSensitivity.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      color: RetroColors.neonCyan,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            Slider(
              value: clampedSensitivity,
              min: 0.7,
              max: 1.8,
              divisions: 11,
              label: '${clampedSensitivity.toStringAsFixed(1)}x',
              onChanged: (value) {
                notifier.setDragSensitivity(value);
              },
            ),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  '0.7x Hassas',
                  style: TextStyle(
                    color: RetroColors.textMuted,
                    fontSize: 11,
                  ),
                ),
                Text(
                  '1.8x Çevik',
                  style: TextStyle(
                    color: RetroColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            const Text(
              'Ülke / Bölge (Sıralama İçin)',
              style: TextStyle(
                color: RetroColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Ulusal ve dünya geneli liderlik tablolarında gösterilecek ülke bayrağı',
              style: TextStyle(
                color: RetroColors.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final activeCode = normalizeCountryCode(settings.countryCode);
                final knownCountry = findCountryByCode(activeCode);
                final countryItems = <CountryInfo>[
                  if (knownCountry == null)
                    CountryInfo(
                      code: activeCode,
                      nameTr: activeCode,
                      nameEn: activeCode,
                    ),
                  ...kSupportedCountries,
                ];

                return DropdownButtonFormField<String>(
                  value: activeCode,
                  isExpanded: true,
                  dropdownColor: RetroColors.surfaceContainer,
                  style: const TextStyle(
                    color: RetroColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: RetroColors.surfaceContainer,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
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
                  items: countryItems
                      .map(
                        (country) => DropdownMenuItem<String>(
                          value: country.code,
                          child: Text(
                            '${country.flag} ${country.nameTr} (${country.code})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (selected) {
                    if (selected == null) return;
                    ref.read(soundManagerProvider).playClick();
                    unawaited(notifier.setCountryCode(selected));
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
