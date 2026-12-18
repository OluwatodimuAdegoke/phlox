# Thread

My own Android photo app for my Immich server on the Pi. Backup comes first; the main feature is a graph of my photos, clustered by what's in them and when they were taken.

- The full plan and every decision so far: [PLAN.md](PLAN.md)
- Designs: the Thread design canvas (claude.ai artifact, private)

## Building

Needs Flutter and the Android SDK.

```bash
flutter build apk --release
```

Release builds are signed with the key described in `android/key.properties`, which is not in git. Without that file the build falls back to the debug key.
