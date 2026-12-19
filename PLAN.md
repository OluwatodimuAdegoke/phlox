# Thread: photo app plan

A personal Android app for my own Immich server on the Pi. It replaces the official Immich mobile app's UI with my own design, and its main feature is a graph of my photos.

Status: planning. No code yet. The app is called Thread (decided 2026-12-18); the folder `photo-app` can be renamed to match.

## Decisions so far

### Platform
- Android only, built with Flutter.
- Main phone: Samsung S25 Ultra. Test phone: S22+.
- Code on GitHub.
- My own app, not a fork of the official Immich app. Code from the official app (AGPL-3.0) may be borrowed where useful. That's fine for personal use; if the app is ever published, its source must be published under AGPL and it can't use Immich's name or logo.

### Server
- Immich runs on the Pi (`/opt/stacks/immich`, Immich 3.4.2 when checked on 2026-12-18) and stays the official, unmodified version.
- The app talks to Immich through its normal API, using an API key.
- Server address is chosen automatically: the Pi's local address on home Wi-Fi, its Tailscale address away from home. Away from home, backup needs the Tailscale app connected on the phone.

### Backup (built first)
Settings are switches that can be changed at any time.

First version:
- Auto-backup of the camera
- Choose extra folders to back up (Screenshots, WhatsApp and so on)
- Wi-Fi only switch
- Charging only switch
- Back up the existing library, not only new photos
- Backup status screen: uploaded, pending, failed, last backup time
- Upload notification while backing up
- Automatic home or Tailscale server address

Later:
- Free up space (delete local copies that are safely on the server)
- Manual upload of chosen photos
- Albums from phone folders

While the app is new, the official Immich app keeps backing up too, as a safety net. Immich spots duplicates by checksum, so photos aren't stored twice.

### Screens
First version:
- First-time setup
- Backup status
- Settings
- Photos timeline
- Photo viewer, with favorite, delete, share, add to album and download
- Albums
- Search (smart search)
- Favorites
- Videos
- Archive
- Trash
- On this phone only (not backed up yet)
- Graph (main feature, see below)

Later: People, Map.
Not planned: Memories.

### Navigation
- Bottom tabs, with backup status as a cloud icon in the top bar (shows pending count or a check, tap to open the backup screen) next to settings.
- Library tab holds Albums, Favorites, Videos, Archive, Trash and On this phone only.
- Taps between tabs, no swiping.
- Three tabs: Photos, Search, Library.
- The graph lives inside the Photos tab, with a Graph or Grid switch at the top of the tab.
- The Photos tab opens on the graph the first time, then on whichever view was used last.

### Design
- The app follows the phone's light or dark setting.
- The graph is always dark, in the style of the Photo Graph brief (near-black background, muted gray dots, thin faint lines, labels only on zoom or tap), whatever the phone's setting.
- Direction (2026-12-18): "Thread", from the design canvas https://claude.ai/artifact/GHdQzUTpAi96YekzMDvsTg. Lowercase Geist with Geist Mono for numbers and dates, warm paper background (#F7F4EF) in light mode and near-black (#121212) in dark mode, with the Tangerine accent.
  - Photos grid: months as mosaic sections (mixed tile sizes, rounded corners, a "+N" tile for the rest), with a thin vertical thread down the left edge and a knot at each month. A month ruler on the right edge for fast scrolling.
  - Backup status as a thin progress line under the title ("backing up · 31 of 43").
  - Graph: the brief's dark style plus a dotted "time thread" joining clusters in date order; tapping a cluster opens a card with thumbnails, Open cluster and Zoom in. This screen is the favorite so far.
  - Navigation: lowercase text tabs (photos, search, library), with a dot marking the active one.
- All first-version screens are drawn in this style on the canvas (2026-12-18): photos grid (light and dark), graph, photo viewer, library, search, backup, settings and first-time setup.
  - Viewer (picked 2026-12-18, option B "print on paper"): the photo as a print with a white border, frame number and time, with the previous and next prints peeking in at the edges. Below it: a link into the photo's graph cluster, camera details, and that day's photos as dots on a thread. Plain text actions (favorite, share, album, save, delete). In dark mode the prints keep their light border on a near-black background (drawn on the canvas as "Viewer B · Print, dark").
  - Library: albums as a row of covers, then favorites, videos, on this phone only, archive and trash as knots on a thread.
  - Backup: a big "31 / 43" count, the file uploading now, the queue (next, failed with retry, done today), totals, and folder switches.
  - Setup: four steps shown as knots on a thread (server, sign in, permissions, folders).
- Theme (picked 2026-12-18, after trying indigo and ink): "Tangerine". Accent #FF5A1F in light mode and #FF7A45 in dark mode, with dark text (#1A0A00) on orange fills. The accent is used only for what's active: the backup line, active tab dot, switches, "+N" tiles, the graph's selected cluster and time thread, and the setup step.
- App icon (picked 2026-12-18): "graph", a tiny version of the graph (a light hub dot, four gray dots, thin lines, a dotted light-gray time thread, and an orange #FF7A45 hub) on near-black #121212. At home-screen size the lines and dots are drawn thicker so they stay visible; the dotted thread is dropped at small sizes.

## Graph (main feature)

Based on my earlier Photo Graph design brief: an Obsidian-style map where photos cluster by what's in them, when they were taken and where. It uses semantic zoom: clusters as dots when zoomed out, sub-clusters in the middle, thumbnails when zoomed in. Tapping a photo opens quick actions.

Built after backup works.

### Where the graph data comes from
Immich already stores an AI fingerprint for every photo (CLIP model `ViT-B-32__openai`, 512 numbers per photo, in the `smart_search` table of its database). The Immich API never returns these, so a small helper service provides them.

### Helper service
- A small container running next to Immich on the Pi, like the other stacks in Dockge.
- Reads fingerprints, dates and locations from Immich's database, read-only. It never writes to Immich.
- Works out clusters and distances and offers its own small API to the app, such as `/graph` and `/similar`.
- Security: the app sends its Immich API key, and the helper checks it with Immich before answering, so only I can use it.
- Immich itself is not modified, so it keeps updating the normal way.

Rejected: modifying Immich's own server to add the endpoint. It would mean building and maintaining my own Immich server image and merging every Immich release, on the part that guards my photos.

Maybe later: propose the endpoint to the Immich project. If they accept it, the helper can go away.

### When something isn't working
| What's down | What happens |
|---|---|
| Helper service | Only the graph is affected. It shows the last graph saved on the phone with a note that it can't update, or "Graph unavailable" with a retry button if nothing is saved yet. Backup, Photos, Search and Library keep working, because they talk to Immich directly. |
| Immich, or the connection to the Pi | New photos queue on the phone and upload once the server is back. Nothing is lost, since the originals are still on the phone. Browsing shows what's saved on the phone and says the server is offline. |

Keeping the helper running:
- Restarts automatically if it crashes.
- Added to the existing monitoring on the Pi (Prometheus, Grafana, blackbox checks) so I can see when it's down.
- An Immich update that changes the database is the main risk. The helper should fail clearly rather than return wrong results, and the fix is updating its query. Immich updates stay deliberate: update, then check the graph.

## System design (decided 2026-12-18)

Three pieces:
1. **Immich on the Pi, unchanged.** Stores photos, runs CLIP, handles search, albums and login.
2. **Thread helper on the Pi.** One extra container in the Immich stack. Reads CLIP fingerprints and dates from Immich's database (read-only), builds the graph, serves it. Checks the app's Immich API key against Immich.
3. **Thread app.** Backs up, browses, draws the graph. Talks to Immich for everything except the graph.

CLIP only ever runs on the Pi (Immich's machine-learning container). The phone does no AI work.

### App
- **State:** Riverpod.
- **Phone database:** Drift (SQLite). Keeps a copy of the library list (via Immich's sync endpoints, fetching only changes), each phone photo's backup status, and the last graph. The grid opens instantly and works offline; backup resumes where it left off.
- **Layers:** screens → state → data (Immich client, helper client, local database). Screens never call servers directly.
- **Code layout:** one folder per feature (backup, photos, graph, viewer, search, library, settings, setup), plus shared code.

### Backup
- **Upload (changed 2026-12-18, user's call): Immich's way.** Android's WorkManager wakes a hidden Flutter engine in the background, which runs the same Dart upload code as the app. File transfers are handed to `background_downloader` so a big upload survives the engine stopping. One Drift database holds both the phone's photos with their backup status and the copy of the server library. The login session stays in flutter_secure_storage (the background engine reads it too). Checked against Immich's own mobile code (BackgroundWorker.kt starts a FlutterEngine; pubspec has drift + background_downloader). Replaces the earlier plan of a native Kotlin uploader, which would have needed the server code twice and two databases.
- Each phone photo is recorded once with a file fingerprint (checksum). Before uploading, ask Immich which ones it already has, so nothing uploads twice (including photos sent earlier by the official app).
- New photos: Android notifies the app when one is added, and a job uploads it within minutes. Safety net: a periodic check every 15 minutes (Android's minimum).
- Wi-Fi only and charging only use WorkManager's built-in conditions.
- The first big backup runs with a visible notification so Android doesn't stop it.
- Server address: try the home address first with a short timeout, then Tailscale. Check again whenever the network changes.

### Helper and graph
- **Language:** Python with FastAPI.
- **Links:** each photo's nearest neighbors by CLIP fingerprint (done in Postgres with Immich's existing vector index), plus links between photos taken close in time.
- **Clusters:** groups of linked photos, labeled with their date range.
- **Layout:** computed on the Pi, so the graph is stable and the phone only draws. Updated within a few minutes of new fingerprints; the app fetches only what changed.
- **Drawing:** one canvas. Zoomed out shows labeled cluster blobs; zooming in opens them into dots, then thumbnails, loaded only for what's on screen.

## Known issues
- None of the 103 photos on the server has a location (checked 2026-12-18), so the graph's location signal has nothing to use yet. Turn on location tags in the Samsung camera, and find out whether location is also being lost during upload.

## Still to decide
Nothing. All planning decisions are made (2026-12-18).

## Build order
Changed 2026-12-18: UI first with sample data, then the backend. The official Immich app keeps backing up until phase 2 step 8 is proven.

Done: project setup (Flutter, Android SDK, private GitHub repo, signing key).

Phase 1, UI with sample data (bundled stock photos, removed in phase 2). All done 2026-12-18:
1. Theme and shared pieces: Tangerine colors, Geist fonts, text tabs, thread line, switches
2. Photos grid (bento mosaic), light and dark
3. Photo viewer
4. Graph, Obsidian-style: live physics, drag, tap a cluster to light it up (big clusters light only their 30 nearest links), zoom into photo thumbnails. The Pi helper sends clusters and similarity links; the phone does the layout.
5. Library and Search
6. Backup, Settings and first-time setup (server, sign in, permissions, folders). Settings and the last Photos view are saved on the phone.

What phase 1 only pretends (each sits behind an interface in lib/data/repositories.dart, swapped in phase 2): photos, albums and lists, search, the graph, backup progress, server checks and sign-in, Android permissions, pause/retry, favorites, new album, sharing, deleting.

Review before phase 2 (2026-12-18). Fixed: graph physics now only compares nearby dots (3,000 photos: 30 ms a frame down to 9 ms); graph thumbnails are released and capped at 300; the graph keeps its layout when switching to the grid and back; old search results are dropped; Android's cloud backup of app data is off; two crashes on closing screens; setup's continue tests the addresses itself.

Must do in phase 2 (security):
- Keep the login session in Android's secure storage (flutter_secure_storage, backed by the Keystore), never in the settings file. Done in step 7. The background uploader is Dart (Immich's way), so it reads the same storage.
- Add the INTERNET permission to the main manifest (Flutter only adds it to debug builds) with a network security config. Done in step 7.
- Plain http (decided 2026-12-18): Immich on the Pi only serves http on 2283 (checked: https doesn't answer), and the official app uses http too. Thread allows plain http only for private addresses (home network 10.x / 192.168.x / 172.16-31.x and Tailscale 100.64-127.x) and refuses it for anything public. Away traffic is encrypted by Tailscale anyway. If https is wanted later, Tailscale Serve (`tailscale serve --bg 2283`) or a subdomain of oluwatodimuadegoke.com with Caddy were the options; only the address in Settings would change. Cloudflare Tunnel was ruled out (public login page, Cloudflare decrypts traffic, 100 MB upload limit).
- Never log the api key or full server responses.
- Big libraries: lay out the graph off the main thread (an isolate), or start from positions the helper sends.
- Build with `--split-per-abi` (about a third of the size).

Phase 2, backend:
7. Immich connection, address switching, real login in setup — done 2026-12-18. Login session (not an API key; user's call) kept in Android secure storage; shows in Immich under Authorized Devices as Thread · Android. Both addresses tried at once, home wins; looks again on network change. Session ended on the server: sign-in screen, then straight back. Photos, backup and graph still sample data.
8. Background backup (Immich's way: WorkManager + hidden Flutter engine) wired into the Backup screen. Parts: (1) real photo permission and phone folders, (2) Drift record of phone photos + uploader with dedupe by checksum, (3) Backup screen live. Done 2026-12-18: parts 1, 2a (uploads while open) and 2b (background). Background: BackupWorker.kt (WorkManager) starts a hidden Flutter engine running backgroundBackup in lib/background.dart; woken by a content-URI trigger on new photos/videos (re-armed each run, queued behind the running one) and a periodic safety check (setting: 15 min / 1 h / 6 h). Wi-fi only and charging only are WorkManager constraints. Uploads use our own http client, not background_downloader (simpler; revisit if long videos fail). Android refuses the foreground notification for runs started in the background, so those run within WorkManager's 10-minute limit; big backups happen with the app open. Photo library plugin in the hidden engine: permission check off, access read via permission_handler.
9. Phone database and sync: real photos in grid, viewer, library, search. Part a done 2026-12-18 and checked on the S22+ by the user: Immich sync stream (AssetsV2, AssetExifsV1, AlbumsV2, AlbumToAssetsV1; acked per batch) into Drift; grid mixes in phone-only photos with a mark (user's call); thumbnails/previews cached up to 500 MB (user's call); videos play; favorites/trash go to the server; smart search. Safety check now hourly by default and skips the Pi when nothing's new. Recent searches are your own (with clear). Shared albums' photos synced (AlbumAssetsV2, schema v3 `mine`). Finished 2026-12-18: viewer actions (share, add to album, save original, trash, delete from phone), new album, search by place, Settings location row.
10. Helper service on the Pi: real graph. Decided 2026-12-18 (user's calls):
   - Its own repo, `thread-helper` (private for now, **to be made public later**: everything generic and easy for others to set up — no secrets in git, settings in one place with this Pi's values as defaults, README, MIT license, schema check on start, published image for arm64 + amd64).
   - Its own stack in Dockge (Immich's stack untouched), on Immich's Docker network.
   - Database: a read-only Postgres user `thread_helper`, made by a short setup step that runs at each stack start: it alone reads Immich's .env (read-only mount), creates the user if missing with a random password, hands it to the helper, exits. The helper never sees Immich's admin password. The README also gives the manual command (create the user yourself, put its password in the helper's .env), with one setting to switch the automatic setup off.
   - Image built by GitHub Actions (arm64 + amd64) and published to ghcr.io; old versions pruned. While private, the Pi keeps a read-only GitHub token to pull it.
   - Rebuild: checks every few minutes and rebuilds about 5 minutes after new fingerprints appear; nothing when nothing changed; plus "rebuild now".
   - No web page (user's call): status and "rebuild graph now" are in Thread (Settings > graph helper on the pi), from the helper's /api/status. /api/health answers only ok or not.
   - Setup sleeps after its job so Dockge shows the stack active; the helper waits for setup's healthcheck.
   - Runs on the same machine as Immich only (user's call): it joins Immich's Docker network; Immich's database stays closed to the network.
   - Port 2290 by default; Thread has a port setting.
   - v0.2.0: cluster names from Immich's AI (machine-learning /predict, ~130 everyday words encoded once and cached), plus place; same-place links (300 m, 3 h).
   - Done 2026-12-18: deployed on byte via Dockge (image public on ghcr.io, repo private), read-only login checked, first graph 14 photos / 2 clusters / 26 links.
