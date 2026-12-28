# Prebid Mobile Android SDK: threat model

The SDK is a library inside a publisher's Android app. It asks a Prebid Server for bids, passes the result to the
publisher's ad server (Google Ad Manager, AdMob, AppLovin MAX), and can render the winning ad itself: HTML and MRAID ads
in a WebView, VAST video, and native ads. It runs with the app's permissions and in the app's process.

## Scope

- `PrebidMobile/PrebidMobile-core`: the SDK. Most of the code that handles untrusted data is under
  `org.prebid.mobile.rendering`.
- `PrebidMobile/PrebidMobile-gamEventHandlers`, `-nextGenEventHandlers`, `-admobAdapters`, `-maxAdapters`: glue to the
  ad server SDKs.
- `scripts/js/`: scripts that the SDK downloads and runs in ad WebViews, so they are production code.

Not in scope: `Example/`, `tools/`, tests, the bundled Open Measurement binaries, the ad server SDKs, and Prebid Server.

## Trust boundaries

**Trusted:** the app and everything it passes to the SDK (configuration, targeting, the Prebid Server URL, plugin
renderers), consent values written by the app's consent platform, the ad server SDKs, and the scripts in `scripts/js/`.

**Not trusted:** everything that starts with an advertiser or bidder. The Prebid Server the publisher chose is honest, but
it relays bidder content, so treat its response as hostile too:

- bid responses: `adm` markup, `ext` fields, native ad JSON, tracking and click URLs;
- VAST documents, including the ones fetched through wrapper redirects, and the media files they name;
- HTML and JavaScript of an ad, which runs in the SDK's WebView and can call the MRAID bridge
  (`BaseJSInterface`, exposed as `jsBridge`);
- responses and redirects from any tracker, click or landing page URL.

An ad may do what ads do: run its own JavaScript in its WebView, load remote content, fire trackers, and send a user who
taps it to a web page, a store or another app.

## What must hold

1. An ad cannot run code outside its WebView, or reach app objects or data beyond the MRAID functions.
2. An ad cannot read or change files of the app, or write outside the places the SDK uses for ad media.
3. An ad cannot start the app's private components, or pass data of its choice to them, through a click URL, deep link
   or `intent:` URL.
4. An ad gets nothing about the user or device that the app or the consent signals withhold: location, advertising ID,
   shared ID.
5. Opening other apps or pages, saving pictures and adding calendar events need an action of the user.
6. One ad cannot read or control another ad, or the ad server's own web views.
7. Malformed input makes that one ad fail. It does not crash or hang the app, or use up its memory or storage.

## Where to look

- `rendering/views/webview/` and `rendering/views/webview/mraid/`: WebView setup, the bridge, `mraid.js` calls.
- `rendering/mraid/methods/`: what each MRAID call does (open, expand, resize, store picture, calendar event).
- `rendering/parser/` and `rendering/video/vast/`: the VAST parser and wrapper handling.
- `rendering/bidding/data/` and `rendering/models/`: bid response parsing.
- `rendering/utils/url/`, `rendering/utils/helpers/ExternalViewerUtils`, `rendering/views/browser/`: click URLs, deep
  links, redirects and the in-app browser.
- `rendering/networking/` and `rendering/loading/`: HTTP, redirects and the media cache.
- `PrebidNativeAd`: native ad parsing, impression and click trackers.

## Severity

- **Critical**: code execution in the app's process, or access to its private files, from an ad.
- **High**: starting private components of the app or controlling its intents; reading data of the app or the user that
  consent or the app withholds; script access across ads.
- **Medium**: opening apps or pages, or writing to shared storage, without an action of the user; an ad that reliably
  crashes the app, or does so again at each start.
- **Low**: a crash or hang that needs unusual conditions; heavy use of memory, storage or network by one ad.

## Not a vulnerability

- Anything that needs a hostile app, a hostile publisher configuration, a rooted device or another app with special
  privileges.
- What an ad does inside its own WebView: its scripts, network requests, or misleading content.
- Cleartext `http` requests that the app's own network security configuration allows.
- False impressions, clicks or viewability reports from an ad about itself.
- Public identifiers in requests (account IDs, configuration IDs, ad unit IDs).

## Building and testing

The image contains the built SDK modules and everything the unit tests need offline. For example:

    ./gradlew :PrebidMobile-core:testReleaseUnitTest --tests '*AdResponseParserVastTest*'

The tests run on the JVM with Robolectric. There is no emulator, and Robolectric's WebView does not run JavaScript, so
behavior inside a WebView can only be shown by reading the code or by calling the bridge classes directly.
