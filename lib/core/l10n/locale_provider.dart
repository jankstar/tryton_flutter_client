// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../config/tryton_config.dart';

// ─── Supported locales ────────────────────────────────────────────────────────

const supportedLocales = [
  Locale('en'),
  Locale('de'),
  Locale('fr'),
  Locale('es'),
  Locale('pt'),
  Locale('pl'),
  Locale('da'),
  Locale('nl'),
  Locale('sv'),
  Locale('fi'),
  Locale('ru'),
];

/// Human-readable names for the supported locales.
const localeNames = {
  'en': 'English',
  'de': 'Deutsch',
  'fr': 'Français',
  'es': 'Español',
  'pt': 'Português',
  'pl': 'Polski',
  'da': 'Dansk',
  'nl': 'Nederlands',
  'sv': 'Svenska',
  'fi': 'Suomi',
  'ru': 'Русский',
};

Locale? _localeOf(String? trytonCode) {
  // Tryton uses "de" but also "es_419" / "zh_CN" – the language part.
  final code = trytonCode?.split('_').first.toLowerCase();
  return supportedLocales.where((l) => l.languageCode == code).firstOrNull;
}

/// The language used last: `client.lang` of `tryton.conf` (spec T12);
/// null when not set or not supported by this client.
Locale? configuredLocale() => _localeOf(TrytonConfig.instance.get('client.lang'));

// ─── Provider ─────────────────────────────────────────────────────────────────

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier() : super(configuredLocale() ?? const Locale('en'));

  /// Apply a Tryton language code (e.g. "de_DE", "en_US", "fr") to the app
  /// locale and persist it. Falls back to 'en' if unsupported.
  Future<void> applyServerLanguage(String? trytonCode) async {
    if (trytonCode == null || trytonCode.isEmpty) return;
    if (!mounted) return;
    state = _localeOf(trytonCode) ?? const Locale('en');
    TrytonConfig.instance.setAll({'client.lang': trytonCode});
  }
}

final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>(
  (ref) => LocaleNotifier(),
);

// ─── BuildContext extension ───────────────────────────────────────────────────

extension L10nExt on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
