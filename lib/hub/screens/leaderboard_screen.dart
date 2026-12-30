import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/sound_manager.dart';
import '../../core/models/score_entry.dart';
import '../../core/network/leaderboard_api.dart';
import '../../core/storage/local_score_repository.dart';
import '../../core/theme/retro_theme.dart';
import '../game_registry.dart';

/// Top-10 pilot leaderboard screen with Oracle Cloud JWT + HMAC-SHA256
/// readiness status card and local score management.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({
    super.key,
    this.gameId = kCanyonStrikeGameId,
  });

  final String gameId;

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    return '$day.$month.$year';
  }

  Future<void> _confirmClearScores(
    BuildContext context,
    WidgetRef ref,
  ) async {
    ref.read(soundManagerProvider).playClick();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: RetroColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: RetroColors.borderSubtle, width: 1.2),
          ),
          title: const Text(
            'Skorları Sıfırla',
            style: TextStyle(
              color: RetroColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'Bu cihazda kayıtlı tüm Canyon Wing yüksek skorları kalıcı olarak silinecek. Devam etmek istiyor musunuz?',
            style: TextStyle(color: RetroColors.textSecondary),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                ref.read(soundManagerProvider).playClick();
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('İPTAL'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: RetroColors.crimsonAlert,
                foregroundColor: RetroColors.textPrimary,
              ),
              onPressed: () {
                ref.read(soundManagerProvider).playClick();
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('SIFIRLA'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      await ref.read(localScoreRepositoryProvider).clearScores(gameId);
      ref.invalidate(gameScoresProvider(gameId));
      ref.invalidate(highScoreProvider(gameId));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Yerel liderlik tablosu sıfırlandı.'),
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = findGameById(gameId);
    final scoresAsync = ref.watch(gameScoresProvider(gameId));
    final config = ref.watch(leaderboardConfigProvider);
    final hasScores = scoresAsync.valueOrNull?.isNotEmpty == true;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Geri',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            ref.read(soundManagerProvider).playClick();
            Navigator.of(context).maybePop();
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('LİDERLİK TABLOSU'),
            Text(
              game != null
                  ? '${game.title} • ${game.subtitle} (Top 10)'
                  : 'Top 10 Pilot Sıralaması',
              style: const TextStyle(
                color: RetroColors.neonCyan,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Skorları Sıfırla',
            icon: const Icon(Icons.delete_sweep_rounded),
            color: hasScores ? RetroColors.crimsonAlert : RetroColors.textMuted,
            onPressed:
                hasScores ? () => _confirmClearScores(context, ref) : null,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _OracleCloudStatusCard(config: config),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.emoji_events_rounded,
                  color: RetroColors.amberGold,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'EN İYİ 10 PİLOT',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: RetroColors.amberGlow,
                        letterSpacing: 1.1,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            scoresAsync.when(
              data: (scores) {
                if (scores.isEmpty) {
                  return const _EmptyScoresPanel();
                }
                return Column(
                  children: <Widget>[
                    for (var i = 0; i < scores.length; i++) ...<Widget>[
                      _ScoreRankTile(
                        rank: i + 1,
                        entry: scores[i],
                        formattedDate: _formatDate(scores[i].achievedAt),
                      ),
                      if (i < scores.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(
                    color: RetroColors.neonCyan,
                  ),
                ),
              ),
              error: (_, __) => const _EmptyScoresPanel(),
            ),
          ],
        ),
      ),
    );
  }
}

class _OracleCloudStatusCard extends StatelessWidget {
  const _OracleCloudStatusCard({required this.config});

  final LeaderboardConfig config;

  @override
  Widget build(BuildContext context) {
    final connected = config.isConfigured;
    final badgeColor =
        connected ? RetroColors.emeraldFuel : RetroColors.neonCyan;
    final badgeBg = connected
        ? const Color.fromRGBO(16, 185, 129, 0.16)
        : const Color.fromRGBO(34, 211, 238, 0.14);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: RetroTheme.panelDecoration(
        borderColor: connected
            ? const Color.fromRGBO(16, 185, 129, 0.55)
            : RetroColors.borderSubtle,
        backgroundColor: RetroColors.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                connected
                    ? Icons.cloud_done_rounded
                    : Icons.shield_outlined,
                color: badgeColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Oracle Cloud API Durumu',
                  style: TextStyle(
                    color: RetroColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor, width: 1),
                ),
                child: Text(
                  config.statusLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            connected
                ? 'Küresel liderlik sunucusu etkin (${config.baseUrl}). Skorlar JWT + HMAC-SHA256 imzalı paketlerle senkronize edilir.'
                : 'JWT + HMAC-SHA256 kriptografik istek imzalama altyapısı hazır. Sunucu adresi (TAMGA_API_BASE_URL) tanımlanana kadar skorlar güvenli çevrimdışı yerel modda saklanır.',
            style: const TextStyle(
              color: RetroColors.textSecondary,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyScoresPanel extends StatelessWidget {
  const _EmptyScoresPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: RetroTheme.panelDecoration(
        backgroundColor: RetroColors.surface,
      ),
      child: const Column(
        children: <Widget>[
          Icon(
            Icons.flight_takeoff_rounded,
            size: 42,
            color: RetroColors.amberGold,
          ),
          SizedBox(height: 12),
          Text(
            'Henüz Kayıtlı Uçuş Skoru Yok',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: RetroColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Canyon Wing görevine kalkış yaparak ilk Top-10 pilot kaydını oluşturun.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: RetroColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreRankTile extends StatelessWidget {
  const _ScoreRankTile({
    required this.rank,
    required this.entry,
    required this.formattedDate,
  });

  final int rank;
  final ScoreEntry entry;
  final String formattedDate;

  Color _medalColor() {
    switch (rank) {
      case 1:
        return RetroColors.amberGold;
      case 2:
        return const Color(0xFFCBD5E1);
      case 3:
        return const Color(0xFFD97706);
      default:
        return RetroColors.surfaceHighlight;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTopThree = rank <= 3;
    final medalColor = _medalColor();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: RetroTheme.panelDecoration(
        borderColor: isTopThree
            ? medalColor.withAlpha(140)
            : RetroColors.borderSubtle,
        backgroundColor:
            rank == 1 ? RetroColors.surfaceContainer : RetroColors.surface,
        radius: 15,
      ),
      child: Row(
        children: <Widget>[
          _RankMedalBadge(rank: rank, color: medalColor, isTopThree: isTopThree),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.playerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RetroColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(34, 211, 238, 0.14),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color.fromRGBO(34, 211, 238, 0.45),
                        ),
                      ),
                      child: Text(
                        'SEKTÖR ${entry.sector}',
                        style: const TextStyle(
                          color: RetroColors.neonCyan,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        formattedDate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: RetroColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                entry.score.toString(),
                style: TextStyle(
                  color: rank == 1
                      ? RetroColors.amberGlow
                      : RetroColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
              const Text(
                'PUAN',
                style: TextStyle(
                  color: RetroColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RankMedalBadge extends StatelessWidget {
  const _RankMedalBadge({
    required this.rank,
    required this.color,
    required this.isTopThree,
  });

  final int rank;
  final Color color;
  final bool isTopThree;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isTopThree ? color : RetroColors.surfaceHighlight,
        shape: BoxShape.circle,
        border: Border.all(
          color: isTopThree ? RetroColors.textPrimary : RetroColors.borderSubtle,
          width: isTopThree ? 1.4 : 1.0,
        ),
      ),
      child: isTopThree
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.military_tech_rounded,
                  size: 15,
                  color: RetroColors.background,
                ),
                Text(
                  '$rank',
                  style: const TextStyle(
                    color: RetroColors.background,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            )
          : Text(
              '#$rank',
              style: const TextStyle(
                color: RetroColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}
