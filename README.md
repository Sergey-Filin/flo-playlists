# FLO Playlists

FLO Playlists shows the track list of any FLO (music-flo.com) chart or curated playlist: title, artist, album, duration and, for charts, rank changes. It's a Flutter app for Android, iOS, macOS, Windows, Linux and the web, and it needs no account or server of its own.

This is an unofficial app. FLO is a trademark of its owner, and this project is not affiliated with or endorsed by FLO. It reads FLO's public but undocumented web API.

## Quick links

- Web app: https://flo-playlists.lotscan.workers.dev
- Privacy policy: https://flo-playlists.lotscan.workers.dev/privacy.html (source in `web/privacy.html`)
- Product overview (PDF): [docs/FLO_Playlists_Product_Overview.pdf](docs/FLO_Playlists_Product_Overview.pdf)
- Releases: https://github.com/Sergey-Filin/flo-playlists/releases

## Features

- Browse FLO's charts from the home screen, or paste a chart or playlist link (or the whole text shared from the FLO app).
- See every track with artist, album and duration. Charts also show rank changes, when FLO last updated the chart, and a "New entries only" filter.
- Search the list by title, artist or album and sort it by any column.
- Open a track's details, jump to the track in FLO, or copy its title.
- Export what the list shows: copy as text or Markdown, save as CSV, or share as text.
- Keep favorites and a list of recently opened charts and playlists. Both stay on the device.
- Open links shared from other apps on Android (iOS needs a Share Extension that isn't set up yet, see below).
- Keyboard and mouse support on desktop and web, screen reader labels, light and dark themes.
- Interface in English, 한국어 and Русский. Switch with the globe button on the home screen. "System" follows the device language. On the web, `?lang=ko` (or `en`, `ru`) in the URL picks the language for that visit.

Lyrics are not shown. They are copyrighted, and showing them would need a decision by the owner and a license.

## Screenshots

Taken for the product overview, from the web build.

| Home (wide) | Chart (phone) |
| --- | --- |
| ![Home screen, wide window](docs/product-overview/img/home_wide.png) | ![Chart on a phone](docs/product-overview/img/chart_phone.png) |

![Chart, wide window](docs/product-overview/img/chart_wide.png)

## Platforms and downloads

The release workflow (`.github/workflows/release.yml`) builds every platform. On a pushed `vX.Y.Z` tag it collects the files into a draft GitHub Release, which is published by hand.

| Platform | What the release produces | Signing |
| --- | --- | --- |
| Web | `flo_playlists-<tag>-web.zip` (JS) and `-web-wasm.zip` | Not applicable. Also deployed to Cloudflare Workers by hand. |
| Android | `flo_playlists-<tag>.apk` and `.aab` | Upload key from repository secrets if set, otherwise the debug key. Debug-signed builds can't go to Google Play. |
| iOS | `flo_playlists-<tag>-ios-unsigned.zip` (`Runner.app`) | Unsigned. It won't install on a real iPhone as is. Signing needs an Apple Developer account. |
| macOS | `flo_playlists-<tag>-macos.zip` (the `.app`) | No signing or notarization step in the workflow. |
| Windows | `flo_playlists-<tag>-windows-x64.zip` (the `Release` folder) | No signing step in the workflow. |
| Linux | `flo_playlists-<tag>-linux-x64.tar.gz` (the bundle) | No signing step in the workflow. |

None of the native builds have been verified on a device or on this machine. See [Native status](#native-status).

## How it works

The app talks to FLO directly from the device. There is no backend, no accounts and no analytics.

```
  device                                       FLO
 +---------------------------------+          +-----------------------------+
 | UI (lib/ui)                     |          | www.music-flo.com/api       |
 |   |                             |  HTTPS   |   chart list, chart tracks, |
 | PlaylistRepository              | -------> |   chart update time,        |
 |   10 min in-memory cache        |          |   track durations, playlist |
 |   |                             |          +-----------------------------+
 | FloApi                          |          | FLO image CDN (covers)      |
 |   15 s per attempt, 2 retries   |          +-----------------------------+
 |                                 |
 | shared_preferences (on device): |
 |   history, favorites, language  |
 +---------------------------------+
```

- `FloApi` gives every request 15 seconds and retries twice on a server error, a connection error or a timeout.
- `PlaylistRepository` keeps loaded playlists in memory for 10 minutes and shares concurrent loads of the same link.
- Recent, favorites and the interface language are saved locally with shared_preferences (localStorage on the web).
- The web version is static files on Cloudflare Workers.

More detail is in [Architecture](#architecture) and [FLO endpoints used](#flo-endpoints-used).

## Privacy

The developer collects nothing: no accounts, analytics, crash reports or ads. Requests go from the device straight to FLO, so FLO sees the IP address and which chart or playlist was opened. History, favorites and the chosen language stay on the device. Full policy: https://flo-playlists.lotscan.workers.dev/privacy.html. Store form notes: `docs/PRIVACY_AND_DATA_SAFETY.md`.

## Development

### Requirements

Flutter 3.50.1, pinned in `pubspec.yaml` (`environment: flutter: 3.50.1`, Dart SDK `^3.14.0`). CI reads that exact version. Desktop targets build only on their own OS. Deploying the web build needs Node for Wrangler (see [Deploy (web)](#deploy-web)).

```
flutter pub get
```

### Running

Web:

```
flutter run -d chrome
```

The web build uses path URLs, so a deep link such as `http://localhost:<port>/detail/chart/3550` opens that chart directly. Unsupported paths show a "Link not supported" page with a way back home.

Mobile and desktop: `flutter run` with an Android device or emulator, or an iOS simulator. On a desktop use `flutter run -d macos`, `-d windows` or `-d linux`; each desktop target builds only on its own OS (`flutter build windows` on Windows, `flutter build linux` on Linux). See [Native status](#native-status) before relying on any of it.

### Tests

Unit and widget tests:

```
flutter test
```

Two test tags are skipped by default in `dart_test.yaml`. `--tags` alone does not run them, they need `--run-skipped` too:

- `golden`: golden screenshots of the playlist screen in `test/ui/golden_test.dart`, compared with `test/goldens/*.png`.

  ```
  flutter test --tags golden --run-skipped
  ```

  Add `--update-goldens` to regenerate the references. Goldens depend on font rendering, and the references are meant to come from the ubuntu CI runner, so a run on macOS or Windows will not match them. See [Limitations](#limitations-and-known-issues).

- `screenshots`: screenshot matrices that write PNGs for a person to look at and assert nothing beyond "no layout errors" (`test/ui/responsive_home_test.dart`, `test/ui/responsive_playlist_test.dart`).

  ```
  flutter test test/ui/responsive_home_test.dart --tags screenshots --run-skipped --dart-define=SHOTS_DIR=/some/dir
  ```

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

### Lints

`analysis_options.yaml` uses `very_good_analysis`. Run:

```
flutter analyze
```

### Localization

Strings live in ARB files in `lib/l10n` (`app_en.arb` is the template, plus `app_ko.arb` and `app_ru.arb`). The Dart files next to them are generated from `l10n.yaml`. After editing an ARB file:

```
flutter gen-l10n
```

The interface language setting is in `lib/data/language_settings.dart` (key `language.v1`, values `system`, `en`, `ko`, `ru`). The saved choice is loaded before the first frame. A `?lang=` value on the web applies to that session only and is never saved; picking a language in the menu (`lib/ui/language_menu.dart`) replaces it and saves the choice.

### App icon and splash

The icon is original art (three white chart bars on #3F3FFF, no FLO marks) in `assets/icon/`. Redraw it with `python3 assets/icon/make_icons.py assets/icon` (pure Python, no PIL). `python3 assets/icon/make_desktop_icons.py` writes the macOS and Windows variants (`icon_macos_1024.png`, `icon_windows_256.png`) into `assets/icon`.

Regenerate the native files with `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`; the config is at the end of `pubspec.yaml`. That gives an Android adaptive and monochrome icon, iOS and web icons, and a splash on Android (including 12+) and iOS. flutter_launcher_icons doesn't generate macOS or Windows icons here (`generate: false`). flutter_native_splash is off for web (`web: false`): the web loading splash is hand-written in `web/index.html` and stays until Flutter draws its first frame.

After `flutter_launcher_icons`, revert its edits to `web/manifest.json` and the `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` lines in `ios/Runner.xcodeproj/project.pbxproj`. `flutter_native_splash` reformats `ios/Runner/Info.plist`, check that diff too.

The UI font is Pretendard 1.3.9 (SIL OFL 1.1) in `assets/fonts/pretendard`, covering Hangul, Latin and Cyrillic.

### CI

`.github/workflows/ci.yml` runs on push to `main` and on pull requests, on `ubuntu-latest`: `flutter pub get`, `flutter analyze`, `flutter test --exclude-tags golden`, the integration test on flutter-tester, and `flutter build web --wasm`. The Flutter version comes from `pubspec.yaml` (`flutter-version-file` needs an exact version).

A separate job runs `flutter test --tags golden --run-skipped` with `continue-on-error: true`, so a failure there does not fail CI. To get ubuntu references, start the workflow by hand (workflow_dispatch): it then runs only the `regenerate-goldens` job. Download the `goldens-ubuntu` artifact and commit it into `test/goldens`.

### Releases

`.github/workflows/release.yml` runs by hand (workflow_dispatch) or on a pushed `v*` tag. It first runs `flutter analyze` and `flutter test --exclude-tags golden`. On a tag push the tag must be `vX.Y.Z`: the build name is the tag without `v` and the build number is the workflow run number. On a manual run the version comes from `pubspec.yaml` (currently `1.0.0+1`).

It uploads one artifact per job:

- `web` and `web-wasm`: `flutter build web --release`, then the same with `--wasm`.
- `android-apk` and `android-aab`: release APK and App Bundle, signed as described below.
- `ios-unsigned`: `flutter build ios --release --no-codesign`, `Runner.app` zipped.
- `macos`: the release `.app`, zipped.
- `windows`: `flutter build windows --release` on `windows-latest`, the `Release` runner folder.
- `linux`: installs the GTK build packages on `ubuntu-latest`, runs `flutter build linux --release` and uploads the bundle as a `.tar.gz`.

The Windows and Linux jobs build from the `windows/` and `linux/` folders in the repo, nothing is generated on the runner. On a `v*` tag a last job collects the artifacts into a draft GitHub Release with a not-affiliated-with-FLO note on top of the generated notes. Re-running it uploads the files again with `--clobber`.

The release workflow has run on GitHub at least once: the Android job failed because receive_sharing_intent needs compileSdk 37, and `android/app/build.gradle.kts` now sets `compileSdk = maxOf(flutter.compileSdkVersion, 37)`. A full run after that fix is not confirmed here.

#### Release signing

Release APKs and AABs are signed with the debug key unless these GitHub secrets are set: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Without them the artifacts are debug-signed and not usable for Google Play. The workflow writes `android/key.properties` and the keystore only for the build and deletes them afterwards; both are gitignored.

### Deploy (web)

The web build is served from Cloudflare Workers static assets. `wrangler.jsonc` points `assets.directory` at `build/web` and sets `not_found_handling` to `single-page-application`, so deep links like `/detail/chart/1` fall back to `index.html`. Workers observability is turned on.

```
flutter build web
npx wrangler deploy
```

Wrangler needs Node 22+ in practice: the deploy failed on 22.4.1 and worked on 24.15.0. Live at https://flo-playlists.lotscan.workers.dev.

`flutter build web --wasm` builds wasm plus a dart2js/CanvasKit fallback. Chromium browsers load the wasm build, others fall back. Multi-threaded skwasm needs `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy` headers from the host; without them it runs single-threaded. The code has no `dart:html` or `package:js` imports, so nothing on that side blocks the wasm compile.

## Project structure

```
lib/
  main.dart              app entry, theme, language and router setup
  data/                  no UI code
    flo_api.dart         FLO JSON API client, timeouts and retries
    flo_exception.dart   error kinds (not found, network, timeout, bad response)
    flo_link.dart        parses FLO links and maps them to app routes
    chart_menu.dart      chart list for the home screen
    models.dart          playlist and track models
    playlist_repository.dart  in-memory cache over FloApi
    history_store.dart   Recent and Favorites storage
    language_settings.dart    interface language setting
  platform/
    incoming_links.dart  links shared from other apps
  ui/                    screens, router, export, track details, language menu, motion
  l10n/                  ARB files and generated localizations (en, ko, ru)
test/                    unit, widget, a11y, golden and screenshot tests, fixtures, goldens
integration_test/        end-to-end test over a mocked HTTP client
assets/                  icon sources and scripts, Pretendard font
web/                     index.html (with splash), manifest, privacy.html
docs/                    privacy and store notes, product overview PDF and its sources
android/ ios/ macos/ windows/ linux/   platform projects
.github/workflows/       ci.yml, release.yml
wrangler.jsonc           Cloudflare Workers config for the web build
```

## Using the app in detail

### Supported links

The app accepts links of the form `https://www.music-flo.com/detail/chart/{id}` (charts) and `https://www.music-flo.com/detail/channel/{id}` (curated playlists). When a link is pasted, the scheme can be omitted, any subdomain of music-flo.com works, and query strings like `?shareId=...` are ignored. Android VIEW intents are narrower, see below.

Text shared from the FLO app is also understood: the link is picked out of the surrounding text, so a share like `[FLO] Some playlist https://www.music-flo.com/detail/channel/51438?shareId=x` opens that playlist. Text without a FLO link shows a short message instead. One share from an iOS Share Extension (a title item plus a url item) is handled as one event: the first item with a FLO link wins, otherwise all texts are joined. This has not been checked on a device.

App routes: `/detail/:kind/:id` is matched case-insensitively (`/Detail/CHART/3550` works), and leading zeros in the id are dropped (`/detail/chart/03550` opens `/detail/chart/3550` and uses the same cache entry).

On Android the app registers for shared `text/plain` and for VIEW intents on `http(s)://music-flo.com` and `www.music-flo.com` with paths under `/detail/chart/` and `/detail/channel/`. Other subdomains are not in the filter. `autoVerify` is false because we cannot publish `assetlinks.json` on music-flo.com, so on Android 12+ these links open in the browser until the user enables them in App info > Open by default > Add links.

### Screens and behavior

- Home lists FLO's 18 charts from the chart menu (`popularityChart`); tapping one opens `/detail/chart/{id}`. If the list fails to load, the section says so and offers Try again.
- The globe button on the home screen opens the language menu: System, then English, 한국어 and Русский, each under its own name.
- The playlist AppBar has a Refresh button besides pull-to-refresh (which is touch only), so web and desktop can reload too. While a refresh runs the button is disabled and shows a spinner.
- Home also shows Favorites and Recent. Recent holds the last 20 opened charts and playlists, newest first, one entry per link; Favorites holds up to 100. Both have covers and a star toggle, Recent entries can be removed one by one or with Clear history. A playlist is recorded once per opening of its page, as soon as tracks are on screen (from the cache or the network). Refreshes don't record it again, and an opening that never shows data is not recorded.
- A chart header shows when FLO last updated the chart, under the period line, in the device time zone and language: only the time if the update was today ("Updated 22:01"), otherwise date and time ("Updated Dec 8, 2026 22:01"). FLO sends this time in Korea time (UTC+9); the app stores it as UTC in `Playlist.updatedAt`. If that request fails, the chart loads without the time.
- Charts have a "New entries only" filter that keeps the tracks FLO marks NEW (`rank.newYn`). It combines with search and sort and stays on across a refresh.
- Tapping a track (or Track details in its context menu) opens a bottom sheet (a dialog in windows 840 px and wider) with the title, the number or chart rank, artist, album and duration (empty fields are hidden), plus "Open track in FLO" (`https://www.music-flo.com/detail/track/{id}/details`, opened in the browser or FLO app) and "Copy title".
- The export menu in the playlist AppBar has: copy as text (name, link, then "1. Artist - Title" lines), copy as Markdown (a table that keeps the original numbers), save as CSV and share as text. It exports what the list shows, after search, filter and sort, numbered by the original position.
- CSV is RFC 4180 (CRLF line ends, fields with quotes, commas or line breaks are quoted), UTF-8 with a BOM so Excel reads Korean, with a header row in the app language. A cell that starts with `=`, `+`, `-` or `@` gets a leading apostrophe so spreadsheets don't run it as a formula. The file goes through the share sheet (share_plus) on Android, iOS, macOS and Windows (share_plus needs Windows 10 1809 or later for files, older versions show "Couldn't export"). On Linux desktop share_plus cannot share files, so Save as CSV copies the CSV text to the clipboard instead. On web the browser share sheet is used if it can share files, otherwise the file is downloaded.
- Sorting by duration keeps tracks without a duration at the end in both directions.
- On phones the playlist name appears in the app bar once the big header title has scrolled fully under the bar. The position is measured from the actual title, so this also works with large text.
- Track list columns (number, rank badge, duration widths) are measured once per track list, width and text size; typing in search or scrolling reuses them.

History, favorites and the interface language live only on the device, in shared_preferences (`SharedPreferencesAsync`, keys `history.v1` and `favorites.v1` as JSON lists, `language.v1` as a language code or `system`; localStorage on the web). Nothing is sent anywhere. Storage errors are ignored, so a broken store just shows empty lists and the device language.

### Keyboard, mouse and accessibility

On the playlist screen (Cmd on macOS and iOS, Ctrl elsewhere):

- Ctrl/Cmd+F jumps to search. Esc clears the search, a second Esc leaves the field.
- Ctrl/Cmd+C copies the playlist link. On a focused track row it copies the track title instead; inside the search field it is the normal text copy.
- Track rows highlight on hover and keyboard focus, and the up and down arrows move between rows (also on web).
- Right click, long press, Shift+F10 or the menu key opens the row menu with Copy title.
- On macOS, Windows and Linux the track list scrollbar is always visible.

Text in the list is not selectable (no `SelectionArea`), because selection would fight the row menu and right click; Copy title covers that need.

In charts, screen readers read the track number as a rank (en "Rank 3", ko "3위"), in other playlists as a plain number (en "Number 3", ko "3번"). A track without an artist has no "by" part. On web the app turns semantics on at startup (`SemanticsBinding.instance.ensureSemantics()`), so screen readers work without the hidden "Enable accessibility" button. The cost is a DOM node per semantics node, updated on frames that change the tree.

## Architecture

`lib/data` has no UI code:

- `FloLink` parses and extracts FLO links and maps them to app routes.
- `FloApi` talks to the FLO JSON API over `package:http` and turns every failure into a `FloException` with a kind (not found, network, timeout, bad response). Every attempt has its own 15 s limit, from the request to the last byte of the body. Without an injected client it retries twice on a 5xx, a connection error or a timed-out attempt (a body that hangs after the headers counts too), so one call can take up to three attempts: about 46 s in the worst case before the timeout error. A caller abort is not retried. An injected client gets the per-attempt limit but no retries.
- `PlaylistRepository` wraps the API with a 10 minute in-memory cache and shares concurrent loads of the same link. It carries the `HistoryStore` for the screens but never writes to it; `PlaylistViewModel` records the open.
- `HistoryStore` (`history_store.dart`) keeps Recent and Favorites behind a `HistoryBackend`: shared_preferences in the app, `MemoryHistoryBackend` in tests.
- `LanguageSettings` (`language_settings.dart`) keeps the interface language on the same `HistoryBackend`.

`lib/ui` holds the screens. `app_router.dart` sets up go_router with `/` for home and `/detail/:kind/:id` nested under it, so a deep link still has a back button. `PlaylistViewModel` keeps the load state, search query, sort order and the new-only filter for one playlist. The pages are `HomePage` and `PlaylistPage`, which switches between a one-pane and a two-pane layout at 840 px. `export.dart` builds the text, Markdown and CSV exports and the export menu; `track_details_sheet.dart` is the track details bottom sheet (a dialog on wide windows); `language_menu.dart` is the globe button. Strings come from `lib/l10n` (ARB files for en, ko and ru, generated with `flutter gen-l10n`).

`lib/platform/incoming_links.dart` defines `IncomingLinks`, the source of text shared from other apps. On Android and iOS it is backed by receive_sharing_intent; on web, desktop and in tests `IncomingLinks.none()` does nothing.

## FLO endpoints used

All requests go to `https://www.music-flo.com/api`:

- `/display/v1/browser/chart/1` for the chart list on the home screen (`popularityChart`).
- `/display/v1/browser/chart/{id}/track/list?size=100` for a chart and its tracks.
- `/display/v1/browser/chart/{id}` for the chart update time (`chart.updateDateTime`, Korea time). The track list response has null there. This call runs next to the track list and is optional.
- `/meta/v1/track/list?trackIdList=...` for track durations, since the chart response has none. If this call fails, the chart is shown without durations.
- `/meta/v1/channel/{id}` for a curated playlist.

This API is undocumented; the endpoints were taken from the site's own web bundle and can change without notice. The site's robots.txt disallows `/api/` for crawlers. The app does not crawl. Opening a chart makes three requests, a playlist one, and the home screen one for the chart list. Each of them can be retried up to two more times on a 5xx, a connection error or a timeout (see Architecture). Read FLO's terms of service before any public release.

## Native status

The Android, iOS, macOS, Windows and Linux project files are configured but none of the native builds have been verified on this machine. Native files were only checked with xmllint and plutil.

The bundle and application id is `io.github.sergeyfilin.floplaylists` on Android, iOS, macOS and Linux (`APPLICATION_ID` in `linux/CMakeLists.txt`). Windows has no such id, the binary is `flo_playlists.exe`.

App name on the device: "FLO Playlists" (en), "FLO 플레이리스트" (ko), "Плейлисты FLO" (ru), the same as `appTitle` in the ARB files. Android has it in `res/values*/strings.xml`, iOS as `CFBundleDisplayName` localized in `ios/Runner/{en,ko,ru}.lproj/InfoPlist.strings`.

Android: `MainActivity` replaces a SEND, SEND_MULTIPLE or VIEW intent relaunched from Recents (`FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`) with a plain MAIN intent, so a shared link is not opened again.

iOS sharing needs a Share Extension target that is not created yet: follow `ios/SHARE_EXTENSION.md`. The Runner `Info.plist` has no `AppGroupId` key, so receive_sharing_intent falls back to `group.<bundle id>` (`group.io.github.sergeyfilin.floplaylists`). Set up the App Group as in step 5 of that file, and add `AppGroupId` only together with a defined `CUSTOM_GROUP_ID`.

iOS privacy manifest: `ios/Runner/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and UserDefaults reasons CA92.1 and 1C8F.1 (the second for receive_sharing_intent's App Group defaults, since that plugin ships no manifest). Notes for the App Store and Play data forms and a privacy policy outline are in `docs/PRIVACY_AND_DATA_SAFETY.md`. The privacy policy page is `web/privacy.html`, live at https://flo-playlists.lotscan.workers.dev/privacy.html. Run Xcode's Generate Privacy Report on an archive before submitting.

## Limitations and known issues

- The FLO API is unofficial and undocumented. It can change or block requests without notice, and FLO's terms of service haven't been checked for a public release. The app name contains the FLO brand, and a store could reject it as a trademark issue (not checked).
- Golden tests: the references in `test/goldens` were made on macOS, while CI compares on ubuntu, so the CI golden job is expected to mismatch until the references are regenerated there (see [CI](#ci)). That job doesn't fail CI.
- Builds are not store-ready: Android is debug-signed unless the signing secrets are set, iOS is unsigned, and the workflow doesn't sign macOS, Windows or Linux builds.
- No native build has been run on a device. iOS sharing into the app needs a Share Extension that doesn't exist yet. Android App Links are not verified, so FLO links open in the browser until the user allows them.
- The web integration test needs a `test_driver/integration_test.dart` that isn't in the repo.

## License

MIT, see `LICENSE`. The bundled Pretendard font is under the SIL Open Font License 1.1 (`assets/fonts/pretendard/OFL.txt`).
