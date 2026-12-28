# Prebid Mobile iOS SDK: threat model

The SDK is a library inside a publisher's iOS app. It asks a Prebid Server for bids, passes the result to the
publisher's ad server (Google Ad Manager, AdMob, AppLovin MAX), and can render the winning ad itself: HTML and MRAID ads
in a WKWebView, VAST video, and native ads. It runs in the app's process, with the permissions the app has been given.

## What this image can build

The SDK needs UIKit and WebKit, so it builds as a whole only with Xcode on macOS. The image builds the
platform-independent part on Linux:

- the VAST parser and the wrapper loader (`AdTypes/Video/Vast/`);
- the OpenRTB request and response models, and the JSON decoding under them (`Prebid/PBMCore/ORTB/`, `ORTB/`);
- the MRAID command parser (`AdTypes/MRAIDCommand.swift`) and the `deeplink+` URL parser (`Utilities/DeepLinkPlus.swift`).

These are the SDK's own source files. `prebid-portable-sync` copies them from `/src` with small edits that Linux needs:
Objective-C attributes, casts and imports, and one line in `VastParser` that makes a malformed document fail, as on iOS.

After a change in `/src`, `prebid-portable-test` copies the sources again and runs the SDK's own tests for them, offline.
`prebid-portable-test --filter VastParserParityTests` runs one test class. The package is in `/opt/prebid-portable`; a
reproduction can go into its `Tests/PrebidMobileTests/` directory.

On Linux, `XMLParser`, `JSONSerialization`, `URL` and `NSRegularExpression` come from swift-corelibs-foundation, not from
Apple's Foundation. If a finding depends on their exact behavior, say so in the report.

Everything else (WebView, MRAID controller, video player, click handling, networking) can only be reviewed by reading it.
Reports from reading are welcome when they give the full path from an untrusted input to the effect. Say that the finding
was not reproduced.

## Scope

- `PrebidMobile/Swift`: the SDK. Most of the code that handles untrusted data is under
  `PrebidMobile/Swift/PrebidMobileRendering`.
- `EventHandlers/`: glue to the ad server SDKs.
- `js/`: scripts that the SDK downloads and runs in ad web views, so they are production code.

Not in scope: `Example/`, `InternalTestApp/`, `tools/`, tests, the bundled Open Measurement framework, the ad server SDKs,
and Prebid Server.

## Trust boundaries

**Trusted:** the app and everything it passes to the SDK (configuration, targeting, the Prebid Server URL, plugin
renderers), consent values written by the app's consent platform, the ad server SDKs, and the scripts in `js/`.

**Not trusted:** everything that starts with an advertiser or bidder. The Prebid Server the publisher chose is honest, but
it relays bidder content, so treat its response as hostile too:

- bid responses: `adm` markup, `ext` fields (including SKAdNetwork data), native ad JSON, tracking and click URLs;
- VAST documents, including the ones fetched through wrapper redirects, and the media files they name;
- HTML and JavaScript of an ad, which runs in the SDK's WKWebView and can send `mraid:` commands;
- responses and redirects from any tracker, click or landing page URL.

An ad may do what ads do: run its own JavaScript in its web view, load remote content, fire trackers, and send a user who
taps it to a web page, the App Store or another app.

## What must hold

1. An ad cannot run code outside its web view, or reach app objects or data beyond the MRAID commands.
2. An ad cannot read or change files of the app.
3. An ad gets nothing about the user or device that the app or the consent signals withhold: location, advertising ID,
   shared ID.
4. Opening other apps, pages or store sheets needs an action of the user.
5. One ad cannot read or control another ad, or the ad server's own web views.
6. Malformed input makes that one ad fail. It does not crash or hang the app, or use up its memory or storage.

## Where to look

Under `PrebidMobile/Swift/PrebidMobileRendering`:

- `AdTypes/AdView/WebView.swift`: web view setup, injected scripts, navigation decisions.
- `AdTypes/AdView/MRAIDController.swift` and `AdTypes/MRAIDCommand.swift`: MRAID commands from the ad.
- `AdTypes/Video/Vast/`: the VAST parser, wrappers and the model behind the player.
- `Prebid/PBMCore/ORTB/` and `ORTB/`: bid response decoding. Look for forced casts, index and number conversions.
- `AdTypes/AdView/AbstractCreativeImpl.swift` and `Utilities/DeepLinkPlus*.swift`: click URLs and deep links.
- `Networking/` and `ServerSideConfiguration/`: requests, downloads and the script cache.

## Severity

- **Critical**: code execution in the app's process, or access to its private files, from an ad.
- **High**: reading data of the app or the user that consent or the app withholds; script access across ads.
- **Medium**: opening apps, pages or store sheets without an action of the user; an ad that reliably crashes the app, or
  does so again at each start.
- **Low**: a crash or hang that needs unusual conditions; heavy use of memory, storage or network by one ad.

## Not a vulnerability

- Anything that needs a hostile app, a hostile publisher configuration or a jailbroken device.
- What an ad does inside its own web view: its scripts, network requests, or misleading content.
- Cleartext `http` requests that the app's own App Transport Security settings allow.
- False impressions, clicks or viewability reports from an ad about itself.
- Public identifiers in requests (account IDs, configuration IDs, ad unit IDs).
