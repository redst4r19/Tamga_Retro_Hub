import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/sound_manager.dart';
import '../../core/models/country_catalog.dart';
import '../../core/models/pilot_profile.dart';
import '../../core/models/score_entry.dart';
import '../../core/network/leaderboard_api.dart';
import '../../core/storage/local_score_repository.dart';
import '../../core/theme/retro_theme.dart';
import '../game_registry.dart';
import '../widgets/pilot_avatar.dart';

/// Multi-scope leaderboard screen supporting **Yerel (Local)**, **Ülke
/// (National)**, and **Dünya (Global)** rankings with Oracle Cloud JWT +
/// HMAC-SHA256 readiness status and offline fallback.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({
    super.key,
    this.gameId = kCanyonStrikeGameId,
  });

  final String gameId;

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  LeaderboardScope _selectedScope = LeaderboardScope.local;

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    return '$day.$month.$year';
  }

  Future<void> _confirmClearScores() async {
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

    if (confirmed == true && mounted) {
      await ref.read(localScoreRepositoryProvider).clearScores(widget.gameId);
      ref.invalidate(gameScoresProvider(widget.gameId));
      ref.invalidate(highScoreProvider(widget.gameId));
      ref.invalidate(leaderboardPageProvider);
      if (mounted) {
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

  String _sectionHeading(String countryCode) {
    switch (_selectedScope) {
      case LeaderboardScope.local:
        return 'BU CİHAZDAKİ EN İYİ 10 PİLOT';
      case LeaderboardScope.country:
        return '${countryFlagFromCode(countryCode)} ${countryDisplayNameTr(countryCode).toUpperCase()} SIRALAMASI';
      case LeaderboardScope.global:
        return 'DÜNYA GENELİ SIRALAMA';
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = findGameById(widget.gameId);
    final settings = ref.watch(playerSettingsProvider);
    final activeCountry = normalizeCountryCode(settings.countryCode);
    final config = ref.watch(leaderboardConfigProvider);
    final localScoresAsync = ref.watch(gameScoresProvider(widget.gameId));
    final unsyncedCount = localScoresAsync.valueOrNull
            ?.where((entry) => !entry.synced)
            .length ??
        0;
    final hasLocalScores = localScoresAsync.valueOrNull?.isNotEmpty == true;

    final query = LeaderboardQuery(
      gameId: widget.gameId,
      scope: _selectedScope,
      countryCode:
          _selectedScope == LeaderboardScope.country ? activeCountry : null,
      limit: _selectedScope == LeaderboardScope.local ? 10 : 50,
    );
    final pageAsync = ref.watch(leaderboardPageProvider(query));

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
                  ? '${game.title} • ${game.subtitle}'
                  : 'Pilot Sıralaması',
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
            color:
                hasLocalScores ? RetroColors.crimsonAlert : RetroColors.textMuted,
            onPressed: hasLocalScores ? _confirmClearScores : null,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _ScopeSegmentBar(
              selectedScope: _selectedScope,
              countryCode: activeCountry,
              onChanged: (nextScope) {
                if (nextScope == _selectedScope) return;
                ref.read(soundManagerProvider).playClick();
                setState(() {
                  _selectedScope = nextScope;
                });
              },
            ),
            const SizedBox(height: 14),
            _OracleCloudStatusCard(
              config: config,
              scope: _selectedScope,
              countryCode: activeCountry,
              unsyncedCount: unsyncedCount,
            ),
            const SizedBox(height: 16),
            pageAsync.when(
              data: (page) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (_selectedScope != LeaderboardScope.local &&
                        page.isOfflineFallback) ...<Widget>[
                      _OfflineScopeNoticeBanner(
                        scope: _selectedScope,
                        countryCode: activeCountry,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_selectedScope != LeaderboardScope.local &&
                        !page.isOfflineFallback &&
                        page.playerEntry != null) ...<Widget>[
                      _PlayerStandingBanner(
                        entry: page.playerEntry!,
                        totalPlayers: page.totalPlayers,
                      ),
                      const SizedBox(height: 14),
                    ],
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.emoji_events_rounded,
                          color: RetroColors.amberGold,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _sectionHeading(activeCountry),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(
                                  color: RetroColors.amberGlow,
                                  letterSpacing: 1.0,
                                ),
                          ),
                        ),
                        if (page.totalPlayers > 0)
                          Text(
                            '${page.totalPlayers} PİLOT',
                            style: const TextStyle(
                              color: RetroColors.textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (page.entries.isEmpty)
                      _EmptyScoresPanel(
                        scope: _selectedScope,
                        countryCode: activeCountry,
                      )
                    else
                      Column(
                        children: <Widget>[
                          for (var i = 0; i < page.entries.length; i++) ...<Widget>[
                            _ScoreRankTile(
                              rank: page.entries[i].rank ?? (i + 1),
                              entry: page.entries[i],
                              formattedDate: _formatDate(page.entries[i].achievedAt),
                            ),
                            if (i < page.entries.length - 1)
                              const SizedBox(height: 10),
                          ],
                        ],
                      ),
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
              error: (_, __) => _EmptyScoresPanel(
                scope: _selectedScope,
                countryCode: activeCountry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScopeSegmentBar extends StatelessWidget {
  const _ScopeSegmentBar({
    required this.selectedScope,
    required this.countryCode,
    required this.onChanged,
  });

  final LeaderboardScope selectedScope;
  final String countryCode;
  final ValueChanged<LeaderboardScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeCountryCode(countryCode);
    final flag = countryFlagFromCode(normalized);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: RetroColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RetroColors.borderSubtle, width: 1.1),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ScopePillButton(
              label: 'Yerel',
              selected: selectedScope == LeaderboardScope.local,
              onTap: () => onChanged(LeaderboardScope.local),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ScopePillButton(
              label: 'Ülke ($flag $normalized)',
              selected: selectedScope == LeaderboardScope.country,
              onTap: () => onChanged(LeaderboardScope.country),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ScopePillButton(
              label: 'Dünya',
              selected: selectedScope == LeaderboardScope.global,
              onTap: () => onChanged(LeaderboardScope.global),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScopePillButton extends StatelessWidget {
  const _ScopePillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? const Color.fromRGBO(245, 158, 11, 0.20)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? RetroColors.amberGold : Colors.transparent,
              width: 1.2,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? RetroColors.amberGlow : RetroColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

class _OracleCloudStatusCard extends StatelessWidget {
  const _OracleCloudStatusCard({
    required this.config,
    required this.scope,
    required this.countryCode,
    required this.unsyncedCount,
  });

  final LeaderboardConfig config;
  final LeaderboardScope scope;
  final String countryCode;
  final int unsyncedCount;

  String _modeBadge() {
    if (config.isCloudReady) return 'Oracle Cloud Bağlı';
    switch (scope) {
      case LeaderboardScope.local:
        return 'Yerel Mod';
      case LeaderboardScope.country:
        return 'Ülke Sıralaması Hazır';
      case LeaderboardScope.global:
        return 'Dünya Sıralaması Hazır';
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = config.isCloudReady;
    final badgeColor =
        connected ? RetroColors.emeraldFuel : RetroColors.neonCyan;
    final badgeBg = connected
        ? const Color.fromRGBO(16, 185, 129, 0.16)
        : const Color.fromRGBO(34, 211, 238, 0.14);

    return Container(
      padding: const EdgeInsets.all(15),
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
                connected ? Icons.cloud_done_rounded : Icons.public_rounded,
                color: badgeColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Sıralama Altyapısı',
                  style: TextStyle(
                    color: RetroColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor, width: 1),
                ),
                child: Text(
                  _modeBadge(),
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            connected
                ? 'Oracle Cloud JWT + HMAC-SHA256 bağlantısı etkin. Dünya ve ${countryDisplayNameTr(countryCode)} sıralamaları canlı güncelleniyor.'
                : 'JWT + HMAC-SHA256 imzalı ulusal ve dünya geneli liderlik istemcisi hazır. Sunucu bağlantısı (TAMGA_API_BASE_URL) eklenene kadar skorlarınız cihazda güvenle saklanır.',
            style: const TextStyle(
              color: RetroColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (unsyncedCount > 0) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color.fromRGBO(245, 158, 11, 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color.fromRGBO(245, 158, 11, 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.cloud_upload_outlined,
                    size: 14,
                    color: RetroColors.amberGlow,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$unsyncedCount yerel skor bulut eşitlemesi bekliyor',
                    style: const TextStyle(
                      color: RetroColors.amberGlow,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OfflineScopeNoticeBanner extends StatelessWidget {
  const _OfflineScopeNoticeBanner({
    required this.scope,
    required this.countryCode,
  });

  final LeaderboardScope scope;
  final String countryCode;

  @override
  Widget build(BuildContext context) {
    final targetLabel = scope == LeaderboardScope.country
        ? '${countryFlagFromCode(countryCode)} ${countryDisplayNameTr(countryCode)} canlı sıralaması'
        : 'Dünya geneli canlı sıralama';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(34, 211, 238, 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color.fromRGBO(34, 211, 238, 0.42),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 17,
              color: RetroColors.neonCyan,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '$targetLabel Oracle Cloud (TAMGA_API_BASE_URL) bağlandığında otomatik olarak aktif olur. Şu an yerel skor önizlemeniz gösteriliyor.',
              style: const TextStyle(
                color: RetroColors.textSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerStandingBanner extends StatelessWidget {
  const _PlayerStandingBanner({
    required this.entry,
    required this.totalPlayers,
  });

  final ScoreEntry entry;
  final int totalPlayers;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: RetroTheme.panelDecoration(
        borderColor: const Color.fromRGBO(245, 158, 11, 0.65),
        backgroundColor: const Color.fromRGBO(245, 158, 11, 0.12),
        radius: 14,
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.person_pin_circle_rounded,
            color: RetroColors.amberGlow,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sıranız: #${entry.rank ?? '-'} / $totalPlayers • ${entry.playerName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RetroColors.amberGlow,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            '${entry.score} PUAN',
            style: const TextStyle(
              color: RetroColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyScoresPanel extends StatelessWidget {
  const _EmptyScoresPanel({
    required this.scope,
    required this.countryCode,
  });

  final LeaderboardScope scope;
  final String countryCode;

  @override
  Widget build(BuildContext context) {
    final subtitle = scope == LeaderboardScope.country
        ? '${countryDisplayNameTr(countryCode)} filtresine ait henüz kayıtlı bir uçuş skoru yok.'
        : 'Canyon Wing görevine kalkış yaparak ilk Top-10 pilot kaydını oluşturun.';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: RetroTheme.panelDecoration(
        backgroundColor: RetroColors.surface,
      ),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.flight_takeoff_rounded,
            size: 42,
            color: RetroColors.amberGold,
          ),
          const SizedBox(height: 12),
          const Text(
            'Henüz Kayıtlı Uçuş Skoru Yok',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: RetroColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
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
    final countryCode = normalizeCountryCode(entry.countryCode);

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
          const SizedBox(width: 8),
          PilotAvatarWidget(avatarId: entry.avatarId, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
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
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: entry.synced
                          ? 'Buluta senkronize edildi'
                          : 'Yerel kayıt',
                      child: Icon(
                        entry.synced
                            ? Icons.cloud_done_rounded
                            : Icons.smartphone_rounded,
                        size: 14,
                        color: entry.synced
                            ? RetroColors.emeraldFuel
                            : RetroColors.textMuted,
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
                    PilotRankBadge(
                      rank: rankForSector(entry.sector),
                      compact: true,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: RetroColors.surfaceHighlight,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: RetroColors.borderSubtle,
                        ),
                      ),
                      child: Text(
                        '${countryFlagFromCode(countryCode)} $countryCode',
                        style: const TextStyle(
                          color: RetroColors.textPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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
                    Text(
                      formattedDate,
                      style: const TextStyle(
                        color: RetroColors.textMuted,
                        fontSize: 11,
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
