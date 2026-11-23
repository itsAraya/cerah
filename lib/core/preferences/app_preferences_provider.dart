import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/notifications/data/notification_listener_service.dart';

class AppPreferencesState {
  final ThemeMode themeMode;
  final Locale locale;

  const AppPreferencesState({
    this.themeMode = ThemeMode.system,
    this.locale = const Locale('id'),
  });

  bool get isEnglish => locale.languageCode == 'en';

  AppPreferencesState copyWith({
    ThemeMode? themeMode,
    Locale? locale,
  }) {
    return AppPreferencesState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppPreferencesState &&
        other.themeMode == themeMode &&
        other.locale.languageCode == locale.languageCode;
  }

  @override
  int get hashCode => Object.hash(themeMode, locale.languageCode);
}

class AppPreferencesNotifier extends StateNotifier<AppPreferencesState> {
  static const String themeModeKey = 'cerah_theme_mode';
  static const String localeCodeKey = 'cerah_locale_code';

  final SharedPreferences? _injectedPrefs;
  final NotificationListenerService _notificationService;

  AppPreferencesNotifier({
    AppPreferencesState initialState = const AppPreferencesState(),
    SharedPreferences? prefs,
    NotificationListenerService? notificationService,
  })  : _injectedPrefs = prefs,
        _notificationService =
            notificationService ?? NotificationListenerService(),
        super(initialState);

  static ThemeMode parseThemeMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  static String serializeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static Locale parseLocale(String? rawCode) {
    if (rawCode == 'en') {
      return const Locale('en');
    }
    return const Locale('id');
  }

  static Future<AppPreferencesState> loadFromPrefs([
    SharedPreferences? prefs,
  ]) async {
    try {
      final resolvedPrefs = prefs ?? await SharedPreferences.getInstance();
      final rawTheme = resolvedPrefs.getString(themeModeKey);
      final rawLocale = resolvedPrefs.getString(localeCodeKey);
      return AppPreferencesState(
        themeMode: parseThemeMode(rawTheme),
        locale: parseLocale(rawLocale),
      );
    } catch (_) {
      return const AppPreferencesState();
    }
  }

  /// Menyinkronkan bahasa aktif (`id` / `en`) ke `SharedPreferences` native
  /// `CerahNotificationListener` pada Android (aman no-op pada Desktop/Web/test).
  Future<void> syncNotificationLocale([String? localeCode]) async {
    try {
      await _notificationService.setNotificationLocale(
        localeCode ?? state.locale.languageCode,
      );
    } catch (_) {
      // Abaikan kegagalan sinkronisasi native agar preferensi UI tetap berjalan mulus
    }
  }

  Future<void> reloadFromPrefs() async {
    final loaded = await loadFromPrefs(_injectedPrefs);
    if (mounted) {
      state = loaded;
    }
    await syncNotificationLocale(loaded.locale.languageCode);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (state.themeMode == mode) return;
    state = state.copyWith(themeMode: mode);
    try {
      final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
      await prefs.setString(themeModeKey, serializeThemeMode(mode));
    } catch (_) {
      // Tetap pertahankan state di RAM apabila lingkungan test belum menginisialisasi disk
    }
  }

  /// Toggle langsung antara Gelap <-> Terang berdasarkan brightness aktual layar,
  /// tanpa pernah berputar ke ThemeMode.system (opsi System tetap tersedia di Settings).
  Future<void> toggleLightDark({required bool isCurrentlyDark}) async {
    await setThemeMode(isCurrentlyDark ? ThemeMode.light : ThemeMode.dark);
  }

  Future<void> setLocale(Locale locale) async {
    final normalized = parseLocale(locale.languageCode);
    if (state.locale.languageCode == normalized.languageCode) return;
    state = state.copyWith(locale: normalized);
    try {
      final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
      await prefs.setString(localeCodeKey, normalized.languageCode);
    } catch (_) {
      // Tetap pertahankan state di RAM apabila lingkungan test belum menginisialisasi disk
    }
    await syncNotificationLocale(normalized.languageCode);
  }
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesNotifier, AppPreferencesState>(
  (ref) => AppPreferencesNotifier(),
);
