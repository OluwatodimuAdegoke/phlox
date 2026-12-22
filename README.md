# Phlox

An Android app that backs up your photos to your own [Immich](https://immich.app) server. It also shows your photos as a graph: similar photos are linked and grouped into clusters.

Phlox is not made by Immich. It uses Immich's normal API and works with a standard Immich server.

## Features

- **Backup:** backs up your camera and any other folders you pick. It runs in the background, even when the app is closed. You can limit it to Wi-Fi or to when the phone is charging. Photos that are already on the server are not uploaded again.
- **Photos:** one grid with your server photos and the photos that are only on your phone. Albums, favorites, videos, archive and trash are there too.
- **Graph:** groups of similar photos, named by what is in them and where they were taken, for example "beach · lisbon". It needs the [Phlox helper](https://github.com/OluwatodimuAdegoke/phlox-helper). You can turn it off in Settings.
- **Search:** Immich's smart search, for example "dog on a beach", with filters for place, date and type.
- **Viewer:** favorite, add to album, edit, save to the phone, share and delete.
- **Sharing:** removes the location from shared photos and videos by default.

## What you need

- An Android phone with Android 7 or newer.
- An Immich server (tested with Immich 3.4).
- For the graph only: the [Phlox helper](https://github.com/OluwatodimuAdegoke/phlox-helper), running on the same machine as Immich.

## Getting started

1. Download the APK from [Releases](https://github.com/OluwatodimuAdegoke/phlox/releases) and install it. Most phones need the `arm64-v8a` one. You can also build it yourself (see below).
2. Enter your server's address, for example `http://192.168.1.20:2283`. Tap **+ another address** to add more, such as its address through a VPN like [Tailscale](https://tailscale.com). Phlox uses the first address in the list that works.
3. Sign in with your Immich email and password. Phlox does not save your password. It only keeps the login session that Immich gives it.
4. Pick the folders to back up.

## Connection safety

- Plain `http://` is only used to reach a server on a network your phone is on: your Wi-Fi, or a VPN to the server's network (like Tailscale or WireGuard, which encrypt it). Never over mobile data itself, or through a VPN that carries all your traffic somewhere else. Public addresses need `https://`.
- Plain `http://` on Wi-Fi can be read by others on the same Wi-Fi. An `https://` address is safer if you have one.
- In Settings, you can lock an address to one Wi-Fi by its name. Phlox then only sends your login to it on that Wi-Fi, so another network with the same numbers doesn't get it. A Wi-Fi name that isn't a common default helps. Android needs location turned on to tell Phlox the Wi-Fi name. Phlox doesn't read where you are. In the background, Phlox knows the Wi-Fi only if the phone hasn't reconnected since Phlox was last open. Otherwise the backup uses your next address.

## Building

You need Flutter 3.44 or newer and the Android SDK.

```bash
flutter pub get
flutter build apk --release --split-per-abi
adb install build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

To make a release, raise `version:` in `pubspec.yaml` and push a matching tag, for example `v1.0.1`. GitHub then builds, signs and publishes the APKs.

To sign your own builds with your own key, create `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Without it, the build uses the debug key.

## Development

```bash
flutter analyze
flutter test
```

The screens are in `lib/features/`, the data code (Immich, backup, library, database) is in `lib/data/`, and the theme and shared widgets are in `lib/core/`. The background backup starts from `android/app/src/main/kotlin/` (`BackupWorker.kt`) and runs the same Dart code as the app.

## License

MIT, see [LICENSE](LICENSE).

The app includes:
- The [Geist](https://github.com/vercel/geist-font) fonts, under the SIL Open Font License 1.1 ([licence](assets/fonts/Geist-LICENSE.txt)).
- [Tabler Icons](https://tabler.io/icons), under the MIT licence ([licence](assets/fonts/TablerIcons-LICENSE.txt)).
- Sample photos from [Unsplash](https://unsplash.com), credited in [manifest.json](assets/sample/manifest.json).
