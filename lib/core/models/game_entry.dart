import 'package:flutter/material.dart';

/// Immutable catalog descriptor for a game hosted inside Tanga Retro Hub.
@immutable
class RetroGameEntry {
  const RetroGameEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tagline,
    required this.isPlayable,
    required this.accentColor,
    required this.secondaryColor,
    this.badgeLabel = '',
  });

  final String id;
  final String title;
  final String subtitle;
  final String tagline;
  final bool isPlayable;
  final Color accentColor;
  final Color secondaryColor;
  final String badgeLabel;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RetroGameEntry &&
        other.id == id &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.tagline == tagline &&
        other.isPlayable == isPlayable &&
        other.accentColor == accentColor &&
        other.secondaryColor == secondaryColor &&
        other.badgeLabel == badgeLabel;
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        subtitle,
        tagline,
        isPlayable,
        accentColor,
        secondaryColor,
        badgeLabel,
      );
}
