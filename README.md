# Thread

An Android photo app for your own [Immich](https://immich.app) server. Backup comes first, and its main feature is a **photo graph**: your photos linked to the ones that look like them, grouped into clusters you can explore, like a graph view of notes.

Thread is an independent app. It isn't made by or affiliated with Immich. It talks to an unmodified Immich server through Immich's normal API.

## What it does

- **Backup:**
  - **What's backed up:** the camera plus any folders you choose, and photos already on the phone too, if you want.
  - **When:** right after a new photo, and every so often with Thread closed. Android runs these checks for you, so they don't drain the battery.
  - **Your rules:** Wi-Fi only, only while charging, and whether videos may use mobile data.
  - **Status:** pause, retry failed ones, and see what's waiting and why.
  - **No duplicates:** photos already on the server (from the official Immich app, say) are spotted by checksum and not sent twice.
- **Photos:** one grid of your library, with photos still only on the phone mixed in. Also the graph, the albums (shared ones too), favorites, videos, archive and trash.
- **The graph:** clusters of similar photos, named from what's in them and where they were taken ("beach · lisbon"). Tap a cluster to see its photos, rename it, or follow links to nearby ones. Built by the [Thread helper](https://github.com/OluwatodimuAdegoke/thread-helper), a small companion that runs next to Immich.
- **Search:** Immich's smart search ("dog on a beach"), plus place, date and type filters.
- **Viewer:** favorite, add to album, save to the phone, trash, and share.
- **Share without location** (on by default): shared photos and videos are copies without where they were taken. This includes the video inside a motion photo. Your backup keeps the location.

## What you need

- An Android phone running Android 7 or newer.
- An Immich server you can sign in to (tested with Immich 3.4).
- For the graph: the [Thread helper](https://github.com/OluwatodimuAdegoke/thread-helper) on the same machine as Immich. Everything else works without it.

## Getting started

1. Install Thread (build it as shown below; there's no store release yet).
2. Enter your server's address:
   - **Home address:** the server's address on your home network, e.g. `http://192.168.1.20:2283`.
   - **Away address (optional):** its [Tailscale](https://tailscale.com) address, e.g. `http://100.x.y.z:2283`, for backing up away from home. Away from home, the Tailscale app needs to be connected on the phone.
   - Or a single `https://` address, if your server has one.
3. Sign in with your Immich email and password. Thread keeps the login session, never the password.
4. Choose the folders to back up, and whether photos already on the phone count. That's it.

Thread picks the right address by itself: home on your Wi-Fi, away elsewhere.

## Security and privacy

- **Plain http only stays private.** Thread sends plain http only to private addresses:
  - your home network: only while on Wi-Fi (or a VPN),
  - Tailscale: only while the VPN is on,
  - the phone itself.

  Anything on the public internet needs https, so a mistyped address can't send your login in the open. Redirects are never followed. On a public Wi-Fi that uses the same address range as your home, someone could still pretend to be your server: https is the full fix.
- **Your login:** the session token is kept in Android's encrypted storage. Signing out ends the session on the server, then clears Thread's copy of your library, thumbnails, downloads, graph and backup record from the phone. Signing in to a different account does the same first.
- **No third parties:** Thread talks only to your server (and the helper on it). No analytics, ads or crash reporting.

## Building

You need Flutter 3.44 or newer and the Android SDK.

```bash
flutter pub get
flutter build apk --release --split-per-abi
adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Release builds are signed with the key described in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), which is not in git. Without it, the build falls back to the debug key and says so.

## Development

```bash
flutter analyze
flutter test
```

The code is in `lib/`:

- **`features/`:** the screens, one folder each (setup, photos and graph, library, search, viewer, backup, settings).
- **`data/`:**
  - `immich/`: the Immich API client, with the network rules.
  - `backup/`: the backup engine, plus the background run through Android's WorkManager.
  - `library/`: the library sync, thumbnails, search, the graph client and sharing.
  - `db/`: the phone's database ([Drift](https://drift.simonbinder.eu)).
- **`core/`:** the theme and shared widgets.

The background backup is in `android/app/src/main/kotlin/` (`BackupWorker.kt`): it runs the same Dart backup code with the app closed.

The app state uses [Riverpod](https://riverpod.dev). The sample data in `lib/data/sample/` drives the tests and screen previews, without a server.

[PLAN.md](PLAN.md) has the design decisions and their reasons.

## License

MIT, see [LICENSE](LICENSE).
