# Privacy: iOS privacy manifest and Google Play Data safety

Notes for filling in the store forms. Nothing here was checked against a real App Store Connect upload or a Play Console submission. Answers marked "owner decision" need the owner, not a developer.

## What the app does with data

Checked in the code (lib/), December 2026:

- Network: only `https://www.music-flo.com/api` (chart and playlist JSON) and the FLO image CDN for covers. No own backend, no analytics, no crash reporting, no ads, no accounts.
- Every request goes straight from the device to FLO, so FLO sees the user's IP address, the user agent and which chart or playlist id was opened. The app does not send anything else.
- Web version only: the page is served by Cloudflare Workers (`wrangler.jsonc`, with `observability` turned on), so Cloudflare gets the usual request metadata for the site (IP address, user agent, requested URL), as any web host does. The Flutter web build also loads its rendering engine (CanvasKit) from `https://www.gstatic.com/flutter-canvaskit/<engine revision>/` and, when a character is missing from the bundled fonts, fallback fonts from `https://fonts.gstatic.com/s/`. Both are Google servers, so Google sees the IP address and user agent of those requests. Checked in `build/web/flutter_bootstrap.js` and `build/web/main.dart.js`; the build does not set `useLocalCanvasKit` or `--no-web-resources-cdn`. The native apps do not make these requests.
- On the device: history of opened charts and playlists and favorites, stored with shared_preferences (kind, id, name, cover URL, time opened). The app itself never sends it anywhere. Backups:
  - Android: `AndroidManifest.xml` sets `android:allowBackup="false"`, so Auto Backup does not upload the app data to the user's Google account. Device-to-device transfer is a separate case. The app targets API 36 (Flutter default), and Android's docs say that for apps targeting Android 12+ "on devices from some device manufacturers, specifying `android:allowBackup="false"` does disable backups to Google Drive, but doesn't disable D2D transfers for the app". To cover that, the manifest also sets `android:dataExtractionRules="@xml/data_extraction_rules"`, and `res/xml/data_extraction_rules.xml` excludes every domain from both `<cloud-backup>` and `<device-transfer>`. Not tested on a device (no Android SDK in this setup). Sources: https://developer.android.com/about/versions/12/backup-restore and https://developer.android.com/guide/topics/data/autobackup, read 2026-12-08.
  - iOS: an iCloud or Finder backup of the iPhone still includes this data. There is no switch for shared_preferences data short of excluding the file from backup in native code. Owner decision.
  - None of this was tested on a device: there is no Android SDK or iPhone on the machine where it was written.
- On the device: the chosen interface language (key `language.v1` in shared_preferences, a language code or `system`). It is stored locally and never sent anywhere.
- Sharing: receive_sharing_intent reads links shared into the app; share_plus and the clipboard export text the user asked to share. url_launcher opens FLO links in the browser or the FLO app.
- Android permission: INTERNET only.

## iOS: ios/Runner/PrivacyInfo.xcprivacy

- `NSPrivacyTracking` false, no tracking domains, `NSPrivacyCollectedDataTypes` empty: the developer collects nothing.
- `NSPrivacyAccessedAPITypes`: `NSPrivacyAccessedAPICategoryUserDefaults` with `CA92.1` (data only the app reads) and `1C8F.1` (data shared inside the app's App Group). The second one is for receive_sharing_intent 1.9.0: it reads the shared items from `UserDefaults(suiteName: <app group>)` and ships no privacy manifest of its own. Apple says a third-party SDK has to declare its own use in its own manifest, so this entry is a fallback, not a guarantee.
- Plugins with their own manifest (checked in the pub cache): shared_preferences_foundation 2.6.2 (UserDefaults, 1C8F.1), url_launcher_ios 6.4.2 and share_plus 13.3.1 (empty). Flutter.framework ships its own PrivacyInfo.xcprivacy. path_provider_foundation 2.6.0 and receive_sharing_intent 1.9.0 have none.
- The file is in the Runner group and the Runner Resources build phase in project.pbxproj. Not build-verified.
- Before submitting: archive in Xcode and run Generate Privacy Report on the archive in Organizer, and check that the report lists the Runner manifest and every plugin. If a share extension target is added later (ios/SHARE_EXTENSION.md), it needs its own PrivacyInfo.xcprivacy with the same UserDefaults entry (1C8F.1), because it writes to the App Group.
- App Store "App Privacy" questionnaire: "Data not collected" fits what the code does. Owner decision, because FLO receiving the IP address is a request to a third party that the app does not control.

Sources: Apple, "Describing use of required reason API" (https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api), the reason codes are from the NSPrivacyAccessedAPIType page of the same documentation, read 2026-12-08.

## Google Play: Data safety form

Every app on any track except internal testing has to fill in the form, also when it collects nothing, and needs a privacy policy URL (per the research notes for this project, sources: https://support.google.com/googleplay/android-developer/answer/10787469 and https://android-developers.googleblog.com/2021/10/launching-data-safety-in-play-console.html; these pages were not reopened for this file).

Suggested answers, owner decision for all of them:

- Does your app collect or share any of the required user data types? No. History and favorites stay in the app's local storage (see the backup note above). Check Play's definition of "collected" in the help page before answering, it was not reread for this file.
- Is all of the user data collected by your app encrypted in transit? Not applicable when nothing is collected; the FLO API calls are HTTPS anyway.
- Do you provide a way for users to request that their data is deleted? Not applicable. The user can clear the history in the app, remove favorites one by one by unstarring them, or uninstall the app.
- Open point: the app sends the opened playlist id to FLO's public API from the user's device. Play's rules on data sent to third parties through an API were not checked for this case. If the owner reads them as "sharing", declare "App activity: other actions" as shared with FLO, not used for tracking.

## Privacy policy text

Both stores want a public URL. The policy is `web/privacy.html` (English, Russian and Korean on one page). It ships with the web build, so it is served at `/privacy.html` on the web app's host (the URL is in README.md). It says:

- the app has no accounts, no analytics and no ads, and the developer receives no data;
- the app loads charts and playlists directly from FLO (music-flo.com), so FLO receives the device's IP address and the requested chart or playlist, under FLO's own privacy policy;
- the web version is hosted on Cloudflare Workers and loads CanvasKit and fallback fonts from Google's gstatic.com, so both see request metadata;
- history and favorites are stored only on the device. The "Clear history" button ("Очистить историю" in Russian, "기록 지우기" in Korean) removes the history only; a favorite goes away when the user unstars it ("Remove from favorites"). Uninstalling the app removes both;
- contact: GitHub issues of the project.

If any of these points changes in the code, update `web/privacy.html` in all three languages.

## Not technical, still a release risk

The app name contains the FLO brand. A store can reject it as a trademark issue. Not checked, an opinion from the research notes.
