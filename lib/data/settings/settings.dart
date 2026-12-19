import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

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
      'settings': jsonEncode(const AppSettings(setupDone: true, homeAddress: 'http://192.168.1.20:2283', awayAddress: 'http://100.100.1.20:2283').toJson()),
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
    this.backupVideos = true,
    this.smallFirst = false,
    this.problemNotes = true,
    this.backupExisting = true,
    this.foldersOn,
    this.backupFrom,
    this.backupPaused = false,
    this.checkEveryMinutes = 60,
    this.helperPort = 2290,
    this.account = '',
    this.photosView = 'graph',
    this.graphOn = true,
    this.showTimeThread = true,
    this.shareWithoutLocation = true,
  });

  final bool setupDone;
  final String homeAddress;
  final String awayAddress;
  final bool wifiOnly;
  final bool chargingOnly;
  final bool videosOnMobileData;

  /// Videos are backed up at all. Off: only photos.
  final bool backupVideos;

  /// Photos before videos, and the smallest ready file first: more photos
  /// are safe sooner on a slow connection.
  final bool smallFirst;

  /// A notification when the backup with Phlox closed hits a problem.
  final bool problemNotes;

  /// Back up photos that were on the phone before Phlox, not only new ones.
  final bool backupExisting;

  /// Phone folders not backed up, by id.
  /// Folders to back up, by id. Null until you choose: then only the
  /// camera's folder (see [backsUp]), so a new folder never starts
  /// uploading by itself.
  final Set<String>? foldersOn;

  /// With "photos already on the phone" off: only photos from this moment
  /// on are backed up. Set the first time backup runs that way.
  final DateTime? backupFrom;

  /// Paused from the backup screen; stays paused after a restart.
  final bool backupPaused;

  /// The background safety check, besides the new-photo wake-up: every
  /// hour unless chosen otherwise (15 is Android's minimum).
  final int checkEveryMinutes;

  /// The graph helper's port, on the same host as Immich.
  final int helperPort;

  /// Whose photos the phone's records are about (server and user id);
  /// empty before the first sign-in. A different account clears them.
  final String account;

  bool backsUp(BackupFolder f) => foldersOn?.contains(f.id) ?? f.camera;

  /// The choice after switching [f] on or off, out of [all] folders.
  AppSettings withFolder(List<BackupFolder> all, BackupFolder f, bool on) {
    final now = {for (final x in all) if (backsUp(x)) x.id, ...?foldersOn};
    on ? now.add(f.id) : now.remove(f.id);
    return copyWith(foldersOn: now);
  }

  /// The Photos tab's last view: "graph" or "grid".
  final String photosView;

  /// Off: no graph anywhere (Photos is the grid only) and nothing asks the
  /// graph helper, for people who don't run it.
  final bool graphOn;
  final bool showTimeThread;

  /// Shared copies leave out where the photo was taken.
  final bool shareWithoutLocation;

  AppSettings copyWith({
    bool? setupDone,
    String? homeAddress,
    String? awayAddress,
    bool? wifiOnly,
    bool? chargingOnly,
    bool? videosOnMobileData,
    bool? backupVideos,
    bool? smallFirst,
    bool? problemNotes,
    bool? backupExisting,
    Set<String>? foldersOn,
    DateTime? backupFrom,
    bool? backupPaused,
    int? checkEveryMinutes,
    int? helperPort,
    String? account,
    String? photosView,
    bool? graphOn,
    bool? showTimeThread,
    bool? shareWithoutLocation,
  }) {
    return AppSettings(
      setupDone: setupDone ?? this.setupDone,
      homeAddress: homeAddress ?? this.homeAddress,
      awayAddress: awayAddress ?? this.awayAddress,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      chargingOnly: chargingOnly ?? this.chargingOnly,
      videosOnMobileData: videosOnMobileData ?? this.videosOnMobileData,
      backupVideos: backupVideos ?? this.backupVideos,
      smallFirst: smallFirst ?? this.smallFirst,
      problemNotes: problemNotes ?? this.problemNotes,
      backupExisting: backupExisting ?? this.backupExisting,
      foldersOn: foldersOn ?? this.foldersOn,
      backupFrom: backupFrom ?? this.backupFrom,
      backupPaused: backupPaused ?? this.backupPaused,
      checkEveryMinutes: checkEveryMinutes ?? this.checkEveryMinutes,
      helperPort: helperPort ?? this.helperPort,
      account: account ?? this.account,
      photosView: photosView ?? this.photosView,
      graphOn: graphOn ?? this.graphOn,
      showTimeThread: showTimeThread ?? this.showTimeThread,
      shareWithoutLocation: shareWithoutLocation ?? this.shareWithoutLocation,
    );
  }

  Map<String, Object> toJson() => {
        'setupDone': setupDone,
        'homeAddress': homeAddress,
        'awayAddress': awayAddress,
        'wifiOnly': wifiOnly,
        'chargingOnly': chargingOnly,
        'videosOnMobileData': videosOnMobileData,
        'backupVideos': backupVideos,
        'smallFirst': smallFirst,
        'problemNotes': problemNotes,
        'backupExisting': backupExisting,
        if (foldersOn != null) 'foldersOn': foldersOn!.toList(),
        if (backupFrom != null) 'backupFrom': backupFrom!.toIso8601String(),
        'backupPaused': backupPaused,
        'checkEvery': checkEveryMinutes,
        'helperPort': helperPort,
        'account': account,
        'photosView': photosView,
        'graphOn': graphOn,
        'showTimeThread': showTimeThread,
        'shareWithoutLocation': shareWithoutLocation,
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
      backupVideos: get('backupVideos', d.backupVideos),
      smallFirst: get('smallFirst', d.smallFirst),
      problemNotes: get('problemNotes', d.problemNotes),
      backupExisting: get('backupExisting', d.backupExisting),
      foldersOn: j['foldersOn'] is List ? {...(j['foldersOn'] as List).whereType<String>()} : d.foldersOn,
      backupFrom: j['backupFrom'] is String ? DateTime.tryParse(j['backupFrom'] as String) : null,
      backupPaused: j['backupPaused'] is bool ? j['backupPaused'] as bool : d.backupPaused,
      // Saved as 'checkEvery' since the default became an hour; the old
      // 'checkEveryMinutes' only ever held the old default, so it's ignored.
      checkEveryMinutes: j['checkEvery'] is int && (j['checkEvery'] as int) >= 15 ? j['checkEvery'] as int : d.checkEveryMinutes,
      helperPort: j['helperPort'] is int && (j['helperPort'] as int) > 0 && (j['helperPort'] as int) < 65536 ? j['helperPort'] as int : d.helperPort,
      account: get('account', d.account),
      photosView: get('photosView', d.photosView),
      graphOn: get('graphOn', d.graphOn),
      showTimeThread: get('showTimeThread', d.showTimeThread),
      shareWithoutLocation: get('shareWithoutLocation', d.shareWithoutLocation),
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
