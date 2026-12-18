import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small key-value storage for settings. The app uses the phone's
/// storage ([PrefsStore]); tests and previews use [MemoryStore].
abstract interface class KeyValueStore {
  String? getString(String key);
  Future<void> setString(String key, String value);
}

class MemoryStore implements KeyValueStore {
  MemoryStore([Map<String, String>? values]) : _values = {...?values};

  final Map<String, String> _values;

  @override
  String? getString(String key) => _values[key];

  @override
  Future<void> setString(String key, String value) async => _values[key] = value;
}

class PrefsStore implements KeyValueStore {
  PrefsStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) => _prefs.setString(key, value);
}

/// Where settings are kept. main() swaps in the phone's storage; without
/// that (tests) it's in memory and setup counts as done.
final storeProvider = Provider<KeyValueStore>((ref) => MemoryStore({
      'settings': jsonEncode(const AppSettings(setupDone: true, homeAddress: 'http://byte.local:2283', awayAddress: 'http://byte:2283').toJson()),
    }));

/// Everything the user picks: addresses, backup rules, folders, views.
class AppSettings {
  const AppSettings({
    this.setupDone = false,
    this.homeAddress = '',
    this.awayAddress = '',
    this.wifiOnly = true,
    this.chargingOnly = false,
    this.videosOnMobileData = false,
    this.backupExisting = true,
    this.foldersOff = const {'whatsapp', 'downloads'},
    this.photosView = 'graph',
    this.showTimeThread = true,
  });

  final bool setupDone;
  final String homeAddress;
  final String awayAddress;
  final bool wifiOnly;
  final bool chargingOnly;
  final bool videosOnMobileData;

  /// Back up photos that were on the phone before Thread, not only new ones.
  final bool backupExisting;

  /// Phone folders not backed up, by id.
  final Set<String> foldersOff;

  /// The Photos tab's last view: "graph" or "grid".
  final String photosView;
  final bool showTimeThread;

  AppSettings copyWith({
    bool? setupDone,
    String? homeAddress,
    String? awayAddress,
    bool? wifiOnly,
    bool? chargingOnly,
    bool? videosOnMobileData,
    bool? backupExisting,
    Set<String>? foldersOff,
    String? photosView,
    bool? showTimeThread,
  }) {
    return AppSettings(
      setupDone: setupDone ?? this.setupDone,
      homeAddress: homeAddress ?? this.homeAddress,
      awayAddress: awayAddress ?? this.awayAddress,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      chargingOnly: chargingOnly ?? this.chargingOnly,
      videosOnMobileData: videosOnMobileData ?? this.videosOnMobileData,
      backupExisting: backupExisting ?? this.backupExisting,
      foldersOff: foldersOff ?? this.foldersOff,
      photosView: photosView ?? this.photosView,
      showTimeThread: showTimeThread ?? this.showTimeThread,
    );
  }

  Map<String, Object> toJson() => {
        'setupDone': setupDone,
        'homeAddress': homeAddress,
        'awayAddress': awayAddress,
        'wifiOnly': wifiOnly,
        'chargingOnly': chargingOnly,
        'videosOnMobileData': videosOnMobileData,
        'backupExisting': backupExisting,
        'foldersOff': foldersOff.toList(),
        'photosView': photosView,
        'showTimeThread': showTimeThread,
      };

  /// Reads saved settings; anything missing or unreadable keeps its default.
  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    T get<T>(String k, T fallback) => j[k] is T ? j[k] as T : fallback;
    return AppSettings(
      setupDone: get('setupDone', d.setupDone),
      homeAddress: get('homeAddress', d.homeAddress),
      awayAddress: get('awayAddress', d.awayAddress),
      wifiOnly: get('wifiOnly', d.wifiOnly),
      chargingOnly: get('chargingOnly', d.chargingOnly),
      videosOnMobileData: get('videosOnMobileData', d.videosOnMobileData),
      backupExisting: get('backupExisting', d.backupExisting),
      foldersOff: j['foldersOff'] is List ? {...(j['foldersOff'] as List).whereType<String>()} : d.foldersOff,
      photosView: get('photosView', d.photosView),
      showTimeThread: get('showTimeThread', d.showTimeThread),
    );
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _key = 'settings';

  @override
  AppSettings build() {
    final raw = ref.watch(storeProvider).getString(_key);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException {
      return const AppSettings();
    }
  }

  /// Changes settings and saves them.
  void update(AppSettings Function(AppSettings s) change) {
    state = change(state);
    ref.read(storeProvider).setString(_key, jsonEncode(state.toJson()));
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
