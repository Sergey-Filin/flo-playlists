# FLO Playlists

A small Flutter app that shows the track list of a FLO (music-flo.com) chart or curated playlist. The home screen lists FLO's charts; you can also paste a FLO link. The app loads the tracks with artist, album, duration and, for charts, the rank change. The list can be searched by title, artist or album and sorted by any column. The UI is localized in English, Korean and Russian.

Lyrics are not shown. They are copyrighted, and showing them would need a decision by the owner and a license.

## Supported links

The app accepts links of the form `https://www.music-flo.com/detail/chart/{id}` (charts) and `https://www.music-flo.com/detail/channel/{id}` (curated playlists). When a link is pasted, the scheme can be omitted, any subdomain of music-flo.com works, and query strings like `?shareId=...` are ignored. Android VIEW intents are narrower, see below.

Text shared from the FLO app is also understood: the link is picked out of the surrounding text, so a share like `[FLO] Some playlist https://www.music-flo.com/detail/channel/51438?shareId=x` opens that playlist. Text without a FLO link shows a short message instead. One share from an iOS Share Extension (a title item plus a url item) is handled as one event: the first item with a FLO link wins, otherwise all texts are joined. This has not been checked on a device.

App routes: `/detail/:kind/:id` is matched case-insensitively (`/Detail/CHART/3550` works), and leading zeros in the id are dropped (`/detail/chart/03550` opens `/detail/chart/3550` and uses the same cache entry).

## Running

Web:

```
flutter run -d chrome
```

The web build uses path URLs, so a deep link such as `http://localhost:<port>/detail/chart/3550` opens that chart directly. Unsupported paths show a "Link not supported" page with a way back home.

Mobile and desktop: `flutter run` with an Android device or emulator, or an iOS simulator. See the native status section below before relying on any of it.

On Android the app registers for shared `text/plain` and for VIEW intents on `http(s)://music-flo.com` and `www.music-flo.com` with paths under `/detail/chart/` and `/detail/channel/`. Other subdomains are not in the filter. `autoVerify` is false because we cannot publish `assetlinks.json` on music-flo.com, so on Android 12+ these links open in the browser until the user enables them in App info > Open by default > Add links.

## Using the app

- Home lists FLO's 18 charts from the chart menu (`popularityChart`); tapping one opens `/detail/chart/{id}`. If the list fails to load, the section says so and offers Try again.
- The playlist AppBar has a Refresh button besides pull-to-refresh (which is touch only), so web and desktop can reload too. While a refresh runs the button is disabled and shows a spinner.
- Home also shows Favorites and Recent. Recent holds the last 20 opened charts and playlists, newest first, one entry per link; Favorites holds up to 100. Both have covers and a star toggle, Recent entries can be removed one by one or with Clear history. A playlist is recorded on every successful load, cached or not; failed loads are not recorded.
- A chart header shows when FLO last updated the chart, under the period line, in the device time zone and language: only the time if the update was today ("Updated 22:01"), otherwise date and time ("Updated Dec 8, 2026 22:01"). FLO sends this time in Korea time (UTC+9); the app stores it as UTC in `Playlist.updatedAt`. If that request fails, the chart loads without the time.
- Charts have a "New entries only" filter that keeps the tracks FLO marks NEW (`rank.newYn`). It combines with search and sort and stays on across a refresh.
- Tapping a track (or Track details in its context menu) opens a bottom sheet with the title, the number or chart rank, artist, album and duration (empty fields are hidden), plus "Open track in FLO" (`https://www.music-flo.com/detail/track/{id}/details`, opened in the browser or FLO app) and "Copy title".
- The export menu in the playlist AppBar has: copy as text (name, link, then "1. Artist - Title" lines), copy as Markdown (a table that keeps the original numbers), save as CSV and share as text. It exports what the list shows, after search, filter and sort, numbered by the original position.
- CSV is RFC 4180 (CRLF line ends, fields with quotes, commas or line breaks are quoted), UTF-8 with a BOM so Excel reads Korean, with a header row in the app language. A cell that starts with `=`, `+`, `-` or `@` gets a leading apostrophe so spreadsheets don't run it as a formula. The file goes through the share sheet (share_plus) on mobile and desktop; on web the browser share sheet is used if it can share files, otherwise the file is downloaded.
- Sorting by duration keeps tracks without a duration at the end in both directions.
- On phones the playlist name appears in the app bar once the big header title has scrolled fully under the bar. The position is measured from the actual title, so this also works with large text.
- Track list columns (number, rank badge, duration widths) are measured once per track list, width and text size; typing in search or scrolling reuses them.

History and favorites live only on the device, in shared_preferences (`SharedPreferencesAsync`, keys `history.v1` and `favorites.v1`, JSON lists; localStorage on the web). Nothing is sent anywhere. Storage errors are ignored, so a broken store just shows empty lists.

Keyboard and mouse on the playlist screen (Cmd on macOS and iOS, Ctrl elsewhere):

- Ctrl/Cmd+F jumps to search. Esc clears the search, a second Esc leaves the field.
- Ctrl/Cmd+C copies the playlist link. On a focused track row it copies the track title instead; inside the search field it is the normal text copy.
- Track rows highlight on hover and keyboard focus, and the up and down arrows move between rows (also on web).
- Right click, long press, Shift+F10 or the menu key opens the row menu with Copy title.
- On macOS, Windows and Linux the track list scrollbar is always visible.

Text in the list is not selectable (no `SelectionArea`), because selection would fight the row menu and right click; Copy title covers that need.

Accessibility: in charts, screen readers read the track number as a rank (en "Rank 3", ko "3위"), in other playlists as a plain number (en "Number 3", ko "3번"). A track without an artist has no "by" part. On web the app turns semantics on at startup (`SemanticsBinding.instance.ensureSemantics()`), so screen readers work without the hidden "Enable accessibility" button. The cost is a DOM node per semantics node, updated on frames that change the tree.

## Tests

Unit and widget tests:

```
flutter test
```

Plain `flutter test` skips the golden tests. They live in `test/ui/golden_test.dart`, carry the `golden` tag, and `dart_test.yaml` marks that tag as skipped. To run them:

```
flutter test --tags golden --run-skipped
```

Add `--update-goldens` to regenerate the references. `--tags golden` alone does not run them. Goldens depend on font rendering, and the references are meant to come from the ubuntu CI runner (see CI below), so a run on macOS or Windows will not match them.

Accessibility checks are in `test/ui/a11y_test.dart`: Flutter's tap target, label and text contrast guidelines on home, error, not found, "Link not supported", loaded and loading screens, phone and wide, light and dark. `test/ui/palette_test.dart` feeds a real cover image through a fake `HttpClient` and checks that the page palette comes from it and is rebuilt for dark mode.

The end-to-end test is in `integration_test/app_test.dart`. It builds the real app over a mocked HTTP client, enters a chart link, checks the tracks, filters them with search and goes back home. It needs no network. Run it headless with:

```
flutter test integration_test/app_test.dart -d flutter-tester
```

On a phone or emulator, pass that device's id to `-d` instead. `flutter test -d chrome` does not support integration tests; on the web they need `flutter drive` with a running chromedriver:

```
chromedriver --port=4444
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d chrome
```

The `test_driver/integration_test.dart` file is not in the repo yet; it is the standard two-line driver that calls `integrationDriver()` from `package:integration_test/integration_test_driver.dart`.

## CI and releases

`.github/workflows/ci.yml` runs on push and pull_request on `ubuntu-latest`: `flutter pub get`, `flutter analyze`, `flutter test --exclude-tags golden`, the integration test on flutter-tester, and `flutter build web --wasm`. The Flutter version comes from `environment: flutter: 3.50.1` in `pubspec.yaml` (`flutter-version-file` needs an exact version).

A separate job runs `flutter test --tags golden --run-skipped` with `continue-on-error`, because the PNGs in `test/goldens` were made on macOS. To get ubuntu references, start the workflow by hand (workflow_dispatch), download the `goldens-ubuntu` artifact and commit it into `test/goldens`.

`.github/workflows/release.yml` runs by hand (workflow_dispatch) or on a pushed `v*` tag and uploads one artifact per job:

- `web` and `web-wasm`: `flutter build web --release`, then the same with `--wasm`.
- `android-apk` and `android-aab`: release APK and App Bundle, signed with the debug key (see `android/app/build.gradle.kts`). Fine for testing, not for Google Play: set up a real upload keystore first.
- `ios-unsigned`: `flutter build ios --release --no-codesign`, `Runner.app` zipped. It does not install on a real iPhone as is. Signing needs the owner's Apple Developer account (certificate and provisioning profile).
- `macos`: the release `.app`, zipped.
- `windows` and `linux`: the repo has no `windows/` or `linux/` folder, so these jobs run `flutter create --platforms=windows .` (or `linux`) on the runner first. Commit real folders to customize those runners.

Neither workflow has been run on GitHub yet.

`flutter build web --wasm` builds wasm plus a dart2js/CanvasKit fallback. Chromium browsers load the wasm build, others fall back. Multi-threaded skwasm needs `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy` headers from the host; without them it runs single-threaded. The code has no `dart:html` or `package:js` imports, so nothing on that side blocks the wasm compile.

## Architecture

`lib/data` has no UI code:

- `FloLink` parses and extracts FLO links and maps them to app routes.
- `FloApi` talks to the FLO JSON API over `package:http` and turns every failure into a `FloException` with a kind (not found, network, timeout, bad response). Without an injected client it retries twice on 5xx and connection errors, so one call can take up to three attempts.
- `PlaylistRepository` wraps the API with a 10 minute in-memory cache and shares concurrent loads of the same link, and records each successful load in the history.
- `HistoryStore` (`history_store.dart`) keeps Recent and Favorites behind a `HistoryBackend`: shared_preferences in the app, `MemoryHistoryBackend` in tests.

`lib/ui` holds the screens. `app_router.dart` sets up go_router with `/` for home and `/detail/:kind/:id` nested under it, so a deep link still has a back button. `PlaylistViewModel` keeps the load state, search query, sort order and the new-only filter for one playlist. The pages are `HomePage` and `PlaylistPage`, which switches between a one-pane and a two-pane layout at 840 px. `export.dart` builds the text, Markdown and CSV exports and the export menu; `track_details_sheet.dart` is the track bottom sheet. Strings come from `lib/l10n` (ARB files for en, ko and ru, generated with `flutter gen-l10n`).

`lib/platform/incoming_links.dart` defines `IncomingLinks`, the source of text shared from other apps. On Android and iOS it is backed by receive_sharing_intent; on web, desktop and in tests `IncomingLinks.none()` does nothing.

## FLO endpoints used

All requests go to `https://www.music-flo.com/api`:

- `/display/v1/browser/chart/1` for the chart list on the home screen (`popularityChart`).
- `/display/v1/browser/chart/{id}/track/list?size=100` for a chart and its tracks.
- `/display/v1/browser/chart/{id}` for the chart update time (`chart.updateDateTime`, Korea time). The track list response has null there. This call runs next to the track list and is optional.
- `/meta/v1/track/list?trackIdList=...` for track durations, since the chart response has none. If this call fails, the chart is shown without durations.
- `/meta/v1/channel/{id}` for a curated playlist.

This API is undocumented; the endpoints were taken from the site's own web bundle and can change without notice. The site's robots.txt disallows `/api/` for crawlers. The app does not crawl. Opening a chart makes three requests, a playlist one, and the home screen one for the chart list. Each of them can be retried up to two more times on a 5xx or connection error (see Architecture). Read FLO's terms of service before any public release.

## App icon and splash

The icon is original art (three white chart bars on #3F3FFF, no FLO marks) in `assets/icon/`. Redraw it with `python3 assets/icon/make_icons.py assets/icon` (pure Python, no PIL). Regenerate the native files with `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`; the config is at the end of `pubspec.yaml`. That gives an Android adaptive and monochrome icon, iOS and web icons, and a splash on Android (including 12+) and iOS; the web splash is off.

After `flutter_launcher_icons`, revert its edits to `web/manifest.json` and the `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` lines in `ios/Runner.xcodeproj/project.pbxproj`. `flutter_native_splash` reformats `ios/Runner/Info.plist`, check that diff too.

## Native status

The Android, iOS and macOS project files are configured but none of the native builds have been verified on this machine. Native files were only checked with xmllint and plutil.

The bundle and application ids stay at the template `com.example.*` values on purpose, because no real id has been chosen yet: `com.example.flo_playlists` on Android, `com.example.floPlaylists` on iOS and macOS. Change them before shipping.

App name on the device: "FLO Playlists" (en), "FLO 플레이리스트" (ko), "Плейлисты FLO" (ru), the same as `appTitle` in the ARB files. Android has it in `res/values*/strings.xml`, iOS as `CFBundleDisplayName` localized in `ios/Runner/{en,ko,ru}.lproj/InfoPlist.strings`.

Android: `MainActivity` replaces a SEND, SEND_MULTIPLE or VIEW intent relaunched from Recents (`FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`) with a plain MAIN intent, so a shared link is not opened again.

iOS sharing needs a Share Extension target that is not created yet: follow `ios/SHARE_EXTENSION.md`. The Runner `Info.plist` has no `AppGroupId` key, so receive_sharing_intent falls back to `group.<bundle id>` (`group.com.example.floPlaylists`). Set up the App Group as in step 5 of that file, and add `AppGroupId` only together with a defined `CUSTOM_GROUP_ID`.

iOS privacy manifest: `ios/Runner/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and UserDefaults reasons CA92.1 and 1C8F.1 (the second for receive_sharing_intent's App Group defaults, since that plugin ships no manifest). Notes for the App Store and Play data forms and a privacy policy outline are in `docs/PRIVACY_AND_DATA_SAFETY.md`; the privacy policy page itself is not written. Run Xcode's Generate Privacy Report on an archive before submitting.
