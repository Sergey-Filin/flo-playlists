# iOS Share Extension setup

This follows the receive_sharing_intent 1.9.0 README (iOS section). The host app side is already done in ios/Runner/Info.plist (the ShareMedia URL scheme). Runner Info.plist has no AppGroupId key on purpose, see step 5. The extension itself is a new Xcode target, which has to be created in Xcode. Nothing here has been built or verified, because Xcode is not usable on the machine where this was written.

The bundle id of Runner is currently com.example.floPlaylists. Change it to your own id before shipping, and use the same id when picking names below.

## 1. Enable Swift Package Manager

The plugin ships as a Swift Package only, with no podspec. Run `flutter config --enable-swift-package-manager`. The project has no Podfile, so there is nothing to deintegrate.

## 2. Create the Share Extension target

Open ios/Runner.xcworkspace in Xcode. Choose File, New, Target, then "Share Extension". Name it "Share Extension". Make sure the deployment target of the extension equals the one of Runner (the plugin needs iOS 13.0 or newer).

If Xcode asks to activate the new scheme, accepting is fine.

## 3. Replace the extension Info.plist

Replace ios/Share Extension/Info.plist with the content below. This variant keeps only text and URL sharing, which is all this app needs (FLO links shared as text or URL). The README example also lists image, video and file rules, you can add them back if wanted.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleVersion</key>
	<string>$(FLUTTER_BUILD_NUMBER)</string>
	<key>NSExtension</key>
	<dict>
		<key>NSExtensionAttributes</key>
		<dict>
			<key>NSExtensionActivationRule</key>
			<dict>
				<key>NSExtensionActivationSupportsText</key>
				<true/>
				<key>NSExtensionActivationSupportsWebURLWithMaxCount</key>
				<integer>1</integer>
			</dict>
		</dict>
		<key>NSExtensionMainStoryboard</key>
		<string>MainInterface</string>
		<key>NSExtensionPointIdentifier</key>
		<string>com.apple.share-services</string>
	</dict>
</dict>
</plist>
```

Step 6 below replaces the storyboard with a principal class. When you do that, remove the NSExtensionMainStoryboard key and its string, and add the NSExtensionPrincipalClass key instead (see step 6). Having both makes the extension load the storyboard.

## 4. Link the plugin into the extension

Runner already gets the plugin from Flutter. The extension needs it too, because it provides RSIShareViewController. In Xcode select the Share Extension target, open the General tab, and under "Frameworks and Libraries" click +. Pick the `receive-sharing-intent` library from the `receive_sharing_intent` Swift package and add it.

## 5. App Groups

The plugin reads the AppGroupId key from Info.plist and falls back to a default only when the key is missing (receive_sharing_intent 1.9.0, ReceiveSharingIntentPlugin.swift `handleUrl` and RSIShareViewController.swift `loadIds`):

- Runner uses `group.<Runner bundle id>`, so `group.com.example.floPlaylists`.
- The extension takes its own bundle id, drops the last dot component and uses `group.<that>`. With the extension id `com.example.floPlaylists.ShareExtension` this is again `group.com.example.floPlaylists`.

So the default setup needs no AppGroupId key and no build setting:

- Keep the extension bundle id as `<Runner bundle id>.<one component>` (Xcode does this by default).
- In Signing & Capabilities, add the App Groups capability to BOTH targets, Runner and Share Extension, with the group `group.com.example.floPlaylists` (match your real bundle id). This also creates Runner.entitlements and the extension entitlements file.

Do not add `AppGroupId = $(CUSTOM_GROUP_ID)` unless you also define CUSTOM_GROUP_ID. An undefined build setting expands to an empty string, the plugin then gets "" instead of nil, the fallback is skipped and UserDefaults opens with an empty suite name. Sharing fails without any error.

If you want a group id that does not follow the `group.<bundle id>` pattern, add the key to both Info.plist files:

```xml
<key>AppGroupId</key>
<string>$(CUSTOM_GROUP_ID)</string>
```

and in Build Settings press + and add a User-Defined setting `CUSTOM_GROUP_ID` with the group id in BOTH targets, for every configuration (Debug, Profile, Release).

You need a paid Apple developer team selected for both targets, otherwise the App Groups capability cannot be provisioned.

## 6. ShareViewController

Replace the generated ios/Share Extension/ShareViewController.swift with:

```swift
import receive_sharing_intent

class ShareViewController: RSIShareViewController {

    // Return false to show the built-in compose sheet instead of
    // jumping into the host app right away. Default is true.
    override func shouldAutoRedirect() -> Bool {
        return true
    }
}
```

Then, in the extension Info.plist, delete the NSExtensionMainStoryboard key with its value, and add this under NSExtension:

```xml
<key>NSExtensionPrincipalClass</key>
<string>$(PRODUCT_MODULE_NAME).ShareViewController</string>
```

You can also delete MainInterface.storyboard from the extension, it is no longer used.

## 7. Build phase order

Select the Runner target, open Build Phases, and drag "Embed Foundation Extensions" above "Thin Binary". Without this you can get a "No such module 'receive_sharing_intent'" error or a build cycle.

## 8. Scene delegate

Already in place. ios/Runner/SceneDelegate.swift subclasses FlutterSceneDelegate and Info.plist declares the scene manifest, which is what the plugin expects. No change needed unless another package also handles incoming URLs, in which case see the plugin README for the optional overrides.

## 9. Dart side

The host app receives the shared text through the ReceiveSharingIntent API on the Dart side. That is handled in lib, not here. The URL scheme `ShareMedia-$(PRODUCT_BUNDLE_IDENTIFIER)` in Runner Info.plist is what the extension uses to open the app after sharing, so do not rename it.

## Known issues from the README

- "No such module 'receive_sharing_intent'" in the extension: link the library as in step 4, and fix the build phase order in step 7.
- "Unable to resolve module dependency": check that SPM is enabled and the extension links the package product.
- "Invalid Bundle ... contains disallowed file 'Frameworks'" on upload: see https://stackoverflow.com/a/25789145/2061365

## Not done

Associated domains (opening https links directly in the app) is optional in the README and was not added. It needs a domain we control.

NSPhotoLibraryUsageDescription from the README is only needed for sharing photos, so it is not in Runner Info.plist.
