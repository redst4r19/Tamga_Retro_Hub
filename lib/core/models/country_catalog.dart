import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Metadata for a country selectable in national & global leaderboards.
@immutable
class CountryInfo {
  const CountryInfo({
    required this.code,
    required this.nameTr,
    required this.nameEn,
  });

  /// Two-letter uppercase ISO 3166-1 alpha-2 country code (e.g. `TR`, `US`).
  final String code;

  /// Turkish display name.
  final String nameTr;

  /// English display name.
  final String nameEn;

  /// Unicode Regional Indicator flag emoji for [code].
  String get flag => countryFlagFromCode(code);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CountryInfo &&
        other.code == code &&
        other.nameTr == nameTr &&
        other.nameEn == nameEn;
  }

  @override
  int get hashCode => Object.hash(code, nameTr, nameEn);
}

final RegExp _iso2Pattern = RegExp(r'^[A-Z]{2}$');

/// Normalizes [raw] to an uppercase 2-letter ISO country code, returning
/// [fallback] when missing or invalid.
String normalizeCountryCode(String? raw, {String fallback = 'TR'}) {
  final normalizedFallback = fallback.trim().toUpperCase();
  final safeFallback =
      _iso2Pattern.hasMatch(normalizedFallback) ? normalizedFallback : 'TR';
  if (raw == null) return safeFallback;
  final candidate = raw.trim().toUpperCase();
  if (_iso2Pattern.hasMatch(candidate)) {
    return candidate;
  }
  return safeFallback;
}

/// Converts a 2-letter ISO country code (e.g. `TR`) into a flag emoji.
/// Returns `'🌐'` if [code] is not a valid 2-letter ASCII code.
String countryFlagFromCode(String code) {
  final upper = code.trim().toUpperCase();
  if (!_iso2Pattern.hasMatch(upper)) {
    return '🌐';
  }
  final first = 0x1F1E6 + (upper.codeUnitAt(0) - 0x41);
  final second = 0x1F1E6 + (upper.codeUnitAt(1) - 0x41);
  return String.fromCharCodes(<int>[first, second]);
}

/// Detects the current device locale's ISO-2 country code, falling back safely
/// to [fallback] in headless or unsupported environments.
String detectDeviceCountryCode({String fallback = 'TR'}) {
  try {
    final raw = PlatformDispatcher.instance.locale.countryCode;
    return normalizeCountryCode(raw, fallback: fallback);
  } catch (_) {
    return normalizeCountryCode(fallback);
  }
}

/// Curated list of supported countries for leaderboard filtering and profiles.
const List<CountryInfo> kSupportedCountries = <CountryInfo>[
  CountryInfo(code: 'TR', nameTr: 'Türkiye', nameEn: 'Turkey'),
  CountryInfo(code: 'AZ', nameTr: 'Azerbaycan', nameEn: 'Azerbaijan'),
  CountryInfo(code: 'CY', nameTr: 'Kıbrıs', nameEn: 'Cyprus'),
  CountryInfo(code: 'DE', nameTr: 'Almanya', nameEn: 'Germany'),
  CountryInfo(code: 'US', nameTr: 'ABD', nameEn: 'United States'),
  CountryInfo(code: 'GB', nameTr: 'Birleşik Krallık', nameEn: 'United Kingdom'),
  CountryInfo(code: 'FR', nameTr: 'Fransa', nameEn: 'France'),
  CountryInfo(code: 'NL', nameTr: 'Hollanda', nameEn: 'Netherlands'),
  CountryInfo(code: 'IT', nameTr: 'İtalya', nameEn: 'Italy'),
  CountryInfo(code: 'ES', nameTr: 'İspanya', nameEn: 'Spain'),
  CountryInfo(code: 'JP', nameTr: 'Japonya', nameEn: 'Japan'),
  CountryInfo(code: 'KR', nameTr: 'Güney Kore', nameEn: 'South Korea'),
  CountryInfo(code: 'CA', nameTr: 'Kanada', nameEn: 'Canada'),
  CountryInfo(code: 'BR', nameTr: 'Brezilya', nameEn: 'Brazil'),
  CountryInfo(code: 'PL', nameTr: 'Polonya', nameEn: 'Poland'),
  CountryInfo(code: 'SE', nameTr: 'İsveç', nameEn: 'Sweden'),
  CountryInfo(code: 'CH', nameTr: 'İsviçre', nameEn: 'Switzerland'),
  CountryInfo(code: 'AT', nameTr: 'Avusturya', nameEn: 'Austria'),
  CountryInfo(code: 'BE', nameTr: 'Belçika', nameEn: 'Belgium'),
  CountryInfo(code: 'AU', nameTr: 'Avustralya', nameEn: 'Australia'),
];

/// Finds a [CountryInfo] entry for [code], or `null` if not in
/// [kSupportedCountries].
CountryInfo? findCountryByCode(String code) {
  final normalized = code.trim().toUpperCase();
  for (final country in kSupportedCountries) {
    if (country.code == normalized) {
      return country;
    }
  }
  return null;
}

/// Returns the Turkish display name for [code], or the normalized ISO code if
/// it is not in [kSupportedCountries].
String countryDisplayNameTr(String code) {
  final normalized = normalizeCountryCode(code);
  return findCountryByCode(normalized)?.nameTr ?? normalized;
}
