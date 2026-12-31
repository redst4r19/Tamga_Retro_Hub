import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/country_catalog.dart';
import '../models/pilot_profile.dart';
import '../models/score_entry.dart';

/// Persistent player preferences & profile shared across the Tanga Retro Hub.
@immutable
class PlayerSettings {
  const PlayerSettings({
    this.sfxEnabled = true,
    this.autoFire = true,
    this.dragSensitivity = 1.2,
    this.countryCode = 'TR',
    this.playerCallsign = 'ACE',
    this.avatarId = kDefaultAvatarId,
    this.bestSector = 1,
  });

  final bool sfxEnabled;
  final bool autoFire;
  final double dragSensitivity;
  final String countryCode;
  final String playerCallsign;
  final String avatarId;
  final int bestSector;

  PlayerSettings copyWith({
    bool? sfxEnabled,
    bool? autoFire,
    double? dragSensitivity,
    String? countryCode,
    String? playerCallsign,
    String? avatarId,
    int? bestSector,
  }) {
    return PlayerSettings(
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      autoFire: autoFire ?? this.autoFire,
      dragSensitivity: dragSensitivity ?? this.dragSensitivity,
      countryCode: countryCode != null
          ? normalizeCountryCode(countryCode)
          : this.countryCode,
      playerCallsign: playerCallsign != null
          ? _sanitizeCallsign(playerCallsign)
          : this.playerCallsign,
      avatarId: avatarId != null ? avatarById(avatarId).id : this.avatarId,
      bestSector: bestSector != null
          ? (bestSector < 1 ? 1 : bestSector)
          : this.bestSector,
    );
  }

  static String _sanitizeCallsign(String raw) {
    final trimmed = raw.trim().toUpperCase();
    if (trimmed.isEmpty) return 'ACE';
    return trimmed.length > 12 ? trimmed.substring(0, 12) : trimmed;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'sfxEnabled': sfxEnabled,
      'autoFire': autoFire,
      'dragSensitivity': dragSensitivity,
      'countryCode': normalizeCountryCode(countryCode),
      'playerCallsign': _sanitizeCallsign(playerCallsign),
      'avatarId': avatarById(avatarId).id,
      'bestSector': bestSector < 1 ? 1 : bestSector,
    };
  }

  factory PlayerSettings.fromJson(Map<String, dynamic> json) {
    final rawSens = json['dragSensitivity'];
    final parsedSens =
        rawSens is num ? rawSens.toDouble().clamp(0.5, 2.5).toDouble() : 1.2;
    final rawCountry = json['countryCode'] as String?;
    final rawCallsign = json['playerCallsign'] as String?;
    final rawAvatar = json['avatarId'] as String?;
    final rawBestSector = json['bestSector'];
    final parsedBestSector =
        rawBestSector is num && rawBestSector.toInt() >= 1
            ? rawBestSector.toInt()
            : 1;
    return PlayerSettings(
      sfxEnabled: json['sfxEnabled'] is bool ? json['sfxEnabled'] as bool : true,
      autoFire: json['autoFire'] is bool ? json['autoFire'] as bool : true,
      dragSensitivity: parsedSens,
      countryCode: normalizeCountryCode(rawCountry),
      playerCallsign:
          rawCallsign != null ? _sanitizeCallsign(rawCallsign) : 'ACE',
      avatarId: avatarById(rawAvatar).id,
      bestSector: parsedBestSector,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlayerSettings &&
        other.sfxEnabled == sfxEnabled &&
        other.autoFire == autoFire &&
        other.dragSensitivity == dragSensitivity &&
        other.countryCode == countryCode &&
        other.playerCallsign == playerCallsign &&
        other.avatarId == avatarId &&
        other.bestSector == bestSector;
  }

  @override
  int get hashCode => Object.hash(
        sfxEnabled,
        autoFire,
        dragSensitivity,
        countryCode,
        playerCallsign,
        avatarId,
        bestSector,
      );
}

/// Local score & settings store backed by [SharedPreferences] with a graceful
/// in-memory fallback when platform plugins are unavailable (e.g. headless tests).
class LocalScoreRepository {
  LocalScoreRepository([this._prefs]);

  static const int maxEntriesPerGame = 10;
  static const String _scoresKeyPrefix = 'tamga_scores_';
  static const String _settingsKey = 'tamga_player_settings';
  static const String _playerIdKey = 'tamga_player_id';

  static final Random _secureRandom = Random.secure();

  SharedPreferences? _prefs;
  bool _prefsUnavailable = false;
  final Map<String, String> _memoryFallback = <String, String>{};

  static Future<LocalScoreRepository> create() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return LocalScoreRepository(prefs);
    } catch (_) {
      return LocalScoreRepository();
    }
  }

  Future<SharedPreferences?> _resolvePrefs() async {
    if (_prefs != null) return _prefs;
    if (_prefsUnavailable) return null;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      _prefsUnavailable = true;
      return null;
    }
  }

  Future<String?> _readString(String key) async {
    final prefs = await _resolvePrefs();
    if (prefs != null) {
      return prefs.getString(key);
    }
    return _memoryFallback[key];
  }

  Future<void> _writeString(String key, String value) async {
    final prefs = await _resolvePrefs();
    if (prefs != null) {
      await prefs.setString(key, value);
    } else {
      _memoryFallback[key] = value;
    }
  }

  Future<void> _removeKey(String key) async {
    final prefs = await _resolvePrefs();
    if (prefs != null) {
      await prefs.remove(key);
    } else {
      _memoryFallback.remove(key);
    }
  }

  String _scoresKey(String gameId) => '$_scoresKeyPrefix$gameId';

  static int _compareScores(ScoreEntry a, ScoreEntry b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return b.achievedAt.toUtc().compareTo(a.achievedAt.toUtc());
  }

  static String _generatePlayerId() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Returns a stable anonymous player ID for this installation, generating and
  /// persisting a 16-byte lowercase hex identifier on first use.
  Future<String> getOrCreatePlayerId() async {
    final existing = await _readString(_playerIdKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final generated = _generatePlayerId();
    await _writeString(_playerIdKey, generated);
    return generated;
  }

  /// Loads up to [maxEntriesPerGame] scores for [gameId], sorted descending.
  Future<List<ScoreEntry>> loadScores(String gameId) async {
    final raw = await _readString(_scoresKey(gameId));
    if (raw == null || raw.isEmpty) {
      return const <ScoreEntry>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <ScoreEntry>[];
      final entries = <ScoreEntry>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          entries.add(ScoreEntry.fromJson(item));
        } else if (item is Map) {
          entries.add(ScoreEntry.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      entries.sort(_compareScores);
      return List<ScoreEntry>.unmodifiable(
        entries.take(maxEntriesPerGame),
      );
    } catch (_) {
      return const <ScoreEntry>[];
    }
  }

  /// Returns all locally stored scores for [gameId] that have not yet been
  /// synced to the Oracle Cloud leaderboard server.
  Future<List<ScoreEntry>> loadUnsyncedScores(String gameId) async {
    final scores = await loadScores(gameId);
    return List<ScoreEntry>.unmodifiable(
      scores.where((entry) => !entry.synced),
    );
  }

  /// Marks a matching local score entry as synced to the cloud server.
  Future<void> markScoreSynced(ScoreEntry target) async {
    final existing = await loadScores(target.gameId);
    if (existing.isEmpty) return;

    var changed = false;
    final targetTime = target.achievedAt.toUtc();
    final updated = existing.map((entry) {
      final isMatch = entry.gameId == target.gameId &&
          entry.playerName == target.playerName &&
          entry.score == target.score &&
          entry.sector == target.sector &&
          entry.achievedAt.toUtc() == targetTime;
      if (isMatch && !entry.synced) {
        changed = true;
        return entry.copyWith(synced: true);
      }
      return entry;
    }).toList(growable: false);

    if (!changed) return;

    final encoded = jsonEncode(
      updated.map((item) => item.toJson()).toList(growable: false),
    );
    await _writeString(_scoresKey(target.gameId), encoded);
  }

  /// Loads the highest stored score for [gameId], or `0` if none exist.
  Future<int> loadHighScore(String gameId) async {
    final scores = await loadScores(gameId);
    if (scores.isEmpty) return 0;
    return scores.first.score;
  }

  /// Persists [entry], keeps top 10 entries sorted descending by score then
  /// newest timestamp, and returns `true` if [entry] sets a new high score.
  Future<bool> saveScore(ScoreEntry entry) async {
    final existing = await loadScores(entry.gameId);
    final previousBest = existing.isEmpty ? 0 : existing.first.score;
    final isNewHighScore = entry.score > previousBest;

    final normalizedEntry = entry.copyWith(
      countryCode: normalizeCountryCode(entry.countryCode),
      avatarId: avatarById(entry.avatarId).id,
    );
    final updated = <ScoreEntry>[...existing, normalizedEntry]
      ..sort(_compareScores);
    final trimmed = updated.take(maxEntriesPerGame).toList(growable: false);
    final encoded = jsonEncode(
      trimmed.map((item) => item.toJson()).toList(growable: false),
    );
    await _writeString(_scoresKey(entry.gameId), encoded);
    return isNewHighScore;
  }

  /// Clears all locally persisted scores for [gameId].
  Future<void> clearScores(String gameId) async {
    await _removeKey(_scoresKey(gameId));
  }

  /// Loads persisted [PlayerSettings], defaulting country code from device locale
  /// when no settings have been persisted yet.
  Future<PlayerSettings> loadSettings() async {
    final raw = await _readString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return PlayerSettings(
        countryCode: detectDeviceCountryCode(fallback: 'TR'),
      );
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PlayerSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return PlayerSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
      return PlayerSettings(
        countryCode: detectDeviceCountryCode(fallback: 'TR'),
      );
    } catch (_) {
      return PlayerSettings(
        countryCode: detectDeviceCountryCode(fallback: 'TR'),
      );
    }
  }

  /// Persists [settings] to local storage.
  Future<void> saveSettings(PlayerSettings settings) async {
    await _writeString(_settingsKey, jsonEncode(settings.toJson()));
  }
}

/// Optional override point for a pre-initialized [SharedPreferences] instance.
/// When left as `null`, [LocalScoreRepository] resolves `SharedPreferences`
/// lazily with a safe in-memory fallback.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Shared [LocalScoreRepository] provider.
final localScoreRepositoryProvider = Provider<LocalScoreRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LocalScoreRepository(prefs);
});

/// Provider returning the installation's persistent anonymous player ID.
final playerIdProvider = FutureProvider<String>((ref) {
  final repository = ref.watch(localScoreRepositoryProvider);
  return repository.getOrCreatePlayerId();
});

/// StateNotifier managing reactive [PlayerSettings] updates.
class PlayerSettingsNotifier extends StateNotifier<PlayerSettings> {
  PlayerSettingsNotifier(this._repository) : super(const PlayerSettings()) {
    _hydrate();
  }

  final LocalScoreRepository _repository;

  Future<void> _hydrate() async {
    final loaded = await _repository.loadSettings();
    if (mounted) {
      state = loaded;
    }
  }

  Future<void> reload() => _hydrate();

  Future<void> update(PlayerSettings next) async {
    state = next;
    await _repository.saveSettings(next);
  }

  Future<void> setSfxEnabled(bool enabled) {
    return update(state.copyWith(sfxEnabled: enabled));
  }

  Future<void> setAutoFire(bool enabled) {
    return update(state.copyWith(autoFire: enabled));
  }

  Future<void> setDragSensitivity(double sensitivity) {
    return update(
      state.copyWith(dragSensitivity: sensitivity.clamp(0.5, 2.5).toDouble()),
    );
  }

  Future<void> setCountryCode(String code) {
    return update(state.copyWith(countryCode: normalizeCountryCode(code)));
  }

  Future<void> setPlayerCallsign(String callsign) {
    return update(state.copyWith(playerCallsign: callsign));
  }

  Future<void> setAvatarId(String avatarId) {
    return update(state.copyWith(avatarId: avatarById(avatarId).id));
  }

  Future<void> recordReachedSector(int sector) async {
    if (sector <= state.bestSector) return;
    await update(state.copyWith(bestSector: sector));
  }
}

/// Reactive provider for [PlayerSettings].
final playerSettingsProvider =
    StateNotifierProvider<PlayerSettingsNotifier, PlayerSettings>((ref) {
  final repository = ref.watch(localScoreRepositoryProvider);
  return PlayerSettingsNotifier(repository);
});

/// Convenience async provider returning the stored high score for a game ID.
final highScoreProvider = FutureProvider.family<int, String>((ref, gameId) {
  final repository = ref.watch(localScoreRepositoryProvider);
  return repository.loadHighScore(gameId);
});

/// Convenience async provider returning the top local scores for a game ID.
final gameScoresProvider =
    FutureProvider.family<List<ScoreEntry>, String>((ref, gameId) {
  final repository = ref.watch(localScoreRepositoryProvider);
  return repository.loadScores(gameId);
});
