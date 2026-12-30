import 'package:flutter/material.dart';

import '../core/models/game_entry.dart';
import '../core/theme/retro_theme.dart';

/// Canonical game identifier for Canyon Wing (Vadi Akıncısı).
const String kCanyonStrikeGameId = 'canyon_strike';

/// Catalog of retro-modern arcade titles hosted inside Tanga Retro Hub.
const List<RetroGameEntry> kRetroGames = <RetroGameEntry>[
  RetroGameEntry(
    id: kCanyonStrikeGameId,
    title: 'Canyon Wing',
    subtitle: 'Vadi Akıncısı',
    tagline:
        'Daralan kanyon geçitlerinde yüksek hızlı jet akını, yakıt ikmali ve köprü imha operasyonu.',
    isPlayable: true,
    accentColor: RetroColors.amberGold,
    secondaryColor: RetroColors.neonCyan,
    badgeLabel: 'OYNA',
  ),
  RetroGameEntry(
    id: 'astro_sentinel',
    title: 'Astro Sentinel',
    subtitle: 'Yörünge Muhafızı',
    tagline:
        'Derin uzay sektörlerinde vektör kalkan savunması ve dalga tabanlı yıldız filosu çatışması.',
    isPlayable: false,
    accentColor: Color(0xFF6366F1),
    secondaryColor: RetroColors.neonCyan,
    badgeLabel: 'YAKINDA',
  ),
  RetroGameEntry(
    id: 'neon_breaker',
    title: 'Neon Breaker',
    subtitle: 'Siber Tuğla Kırıcı',
    tagline:
        'Reaktif neon enerji blokları, çoklu plazma küresi fiziği ve aşırı yükleme güçlendirmeleri.',
    isPlayable: false,
    accentColor: Color(0xFFEC4899),
    secondaryColor: RetroColors.amberGold,
    badgeLabel: 'YAKINDA',
  ),
];

/// Looks up a registered [RetroGameEntry] by its unique [id], or returns `null`
/// when no matching entry exists.
RetroGameEntry? findGameById(String id) {
  for (final entry in kRetroGames) {
    if (entry.id == id) {
      return entry;
    }
  }
  return null;
}
