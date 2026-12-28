# Prebid Mobile iOS SDK. The SDK needs UIKit and WebKit, so the whole of it builds only with Xcode on macOS. The code
# that parses what comes from the network needs neither: the VAST parser and wrapper loader, the OpenRTB request and
# response models, the MRAID command parser and the deeplink+ parser. This image builds those SDK sources on Linux and
# runs the SDK's own tests for them. The rest of the SDK is in /src for reading.
FROM swift:6.3-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates git python3 ripgrep \
    && rm -rf /var/lib/apt/lists/*

# scanner contract: the checkout lives inside the image, at /src
COPY . /src

# /opt/prebid-portable is a SwiftPM package with copies of those sources and tests. prebid-portable-sync makes the
# copies, so after a change in /src, `prebid-portable-test` tests the changed code.
WORKDIR /opt/prebid-portable
COPY <<'SWIFT' Package.swift
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PrebidPortable",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PrebidMobile"),
        .testTarget(name: "PrebidMobileTests", dependencies: ["PrebidMobile"]),
    ]
)
SWIFT
COPY <<'SWIFT' Sources/PrebidMobile/Shims.swift
// Stand-ins for what the portable sources mention but Linux lacks: UIKit, WebKit and CoreFoundation's type IDs.
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#if canImport(FoundationXML)
import FoundationXML
#endif

final class UIDevice {}

final class UIScreen {
    static let main = UIScreen()
    let bounds = CGRect(origin: .zero, size: CGSize(width: 390, height: 844))
}

public class UserAgentService: NSObject {
    static let shared = UserAgentService()
}

#if !canImport(Darwin)
// Enough for `CFGetTypeID(number) != CFBooleanGetTypeID()`, which tells a JSON number from a JSON boolean.
func CFBooleanGetTypeID() -> Bool { true }
func CFGetTypeID(_ number: NSNumber) -> Bool { ["c", "B"].contains(String(cString: number.objCType)) }
#endif

extension XMLParser {
    /// Whether Apple's parser would have given up. Linux can return true from `parse()` after a fatal error. It also
    /// reports namespace problems (libxml2 codes 99, 100 and 200-205), which Apple's parser accepts.
    var stoppedOnError: Bool {
        guard let code = (parserError as NSError?)?.code else { return false }
        return ![99, 100].contains(code) && !(200...205).contains(code)
    }
}
SWIFT
COPY <<'SWIFT' Tests/PrebidMobileTests/TestSupport.swift
// The parts of PrebidMobileTests/RenderingTests/Utilities that the portable tests use, without UIKit.
import Foundation
import XCTest

typealias JsonDictionary = [String: Any]

/// A number as Apple's Foundation prints it: a whole one without ".0".
func appleText(_ number: NSNumber) -> String {
    let text = "\(number)"
    return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
}

final class UtilitiesForTesting {
    static let sampleFiles = (ProcessInfo.processInfo.environment["PREBID_SRC"] ?? "/src")
        + "/PrebidMobileTests/RenderingTests/SampleFiles"

    static func loadFileAsDataFromBundle(_ name: String) -> Data? {
        guard let paths = FileManager.default.enumerator(atPath: sampleFiles) else { return nil }
        for case let path as String in paths where path.split(separator: "/").last.map(String.init) == name {
            return FileManager.default.contents(atPath: sampleFiles + "/" + path)
        }
        return nil
    }
}
SWIFT
COPY --chmod=755 <<'BASH' /usr/local/bin/prebid-portable-sync
#!/bin/bash
# Copies the platform-independent SDK sources and their tests from /src into the SwiftPM package that builds on
# Linux, and adapts them. Linux has no Objective-C runtime, so no @objc and no `as` between Swift and NS types, and
# Foundation's XML and networking are separate modules. isValidURL(), which none of these sources call, is left out:
# it needs NSDataDetector.
set -euo pipefail
SRC="${PREBID_SRC:-/src}"
PKG="${PREBID_PORTABLE:-/opt/prebid-portable}"
SDK="$SRC/PrebidMobile/Swift"
RENDERING="$SDK/PrebidMobileRendering"
TESTS="$SRC/PrebidMobileTests/RenderingTests"

rm -rf "$PKG/Sources/PrebidMobile/SDK" "$PKG/Tests/PrebidMobileTests/SDK"
mkdir -p "$PKG/Sources/PrebidMobile/SDK" "$PKG/Tests/PrebidMobileTests/SDK"

adapt() { # adapt <destination directory> <file>...
  local to="$1" file; shift
  for file in "$@"; do
    sed -E \
      -e 's/@objc\([^)]*\) ?//g; s/@objcMembers ?//g; s/@objc ?//g' \
      -e 's/\(([A-Za-z]+) as NSString\)/NSString(string: \1)/g; s/= ([A-Za-z]+) as NSString$/= NSString(string: \1)/' \
      -e 's/\((\([^()]*\)) as NSString\)/NSString(string: \1)/g' \
      -e 's/\((NSString\([^()]*\)\.lowercased) as NSString\)/NSString(string: \1)/g' \
      -e '/^    func isValidURL\(\)/,/^    }$/d; s/CGFloat\(truncating: ([A-Za-z]+)\)/CGFloat(\1.doubleValue)/' \
      -e 's/self as String/self.description/g; s/append\((.*) as NSNumber\)$/append(NSNumber(value: \1))/' \
      -e 's/^import UIKit$/import Foundation/' \
      -e 's/^import Foundation$/import Foundation\
#if canImport(FoundationXML)\
import FoundationXML\
#endif\
#if canImport(FoundationNetworking)\
import FoundationNetworking\
#endif/' \
      "$file" > "$to/$(basename "$file")"
  done
}

adapt "$PKG/Sources/PrebidMobile/SDK" \
  "$RENDERING"/AdTypes/Video/Vast/*.swift \
  "$RENDERING"/VastGlobals.swift \
  "$RENDERING"/AdTypes/MRAIDCommand.swift \
  "$RENDERING"/Utilities/MRAID{Constants,State}.swift \
  "$RENDERING"/Prebid/PBMCore/ORTB/{Request,Response,Prebid}/*.swift \
  "$RENDERING"/Prebid/PBMCore/{PBMJsonCoding,PBMError}.swift \
  "$RENDERING"/Networking/PrebidServer{Response,ConnectionProtocol}.swift \
  "$RENDERING"/ORTB/*.swift \
  "$RENDERING"/Utilities/EventTracker/VideoVerificationParameters.swift \
  "$RENDERING"/Utilities/DeepLinkPlus.swift \
  "$RENDERING"/ExtensionsAndWrappers/{,NS}String+*Extensions.swift \
  "$SDK"/Utils/{JSONParsing,URL+Extensions}.swift \
  "$SDK"/{Constants,ResultCode}.swift \
  "$SDK"/AdUnits/Parameters/Signals.swift "$SDK"/AdUnits/Parameters/SingleContainerInt.swift \
  "$SDK"/Logging/*.swift

# After a fatal XML error, Apple's XMLParser never reports the end of the document, but the Linux one does. VastParser
# takes that report as success, so without this edit a malformed document would parse on Linux and not on iOS.
# stoppedOnError is in Shims.swift.
sed -i.bak 's/^        xmlParser\.parse()$/        if !xmlParser.parse() || xmlParser.stoppedOnError { parseSuccessful = false }/' \
  "$PKG/Sources/PrebidMobile/SDK/VastParser.swift"
grep -q 'if !xmlParser.parse()' "$PKG/Sources/PrebidMobile/SDK/VastParser.swift"

adapt "$PKG/Tests/PrebidMobileTests/SDK" \
  "$TESTS"/Tests/VASTTests/VastParserParity{Cases,Expectations,Tests}.swift \
  "$TESTS"/Tests/VASTTests/VastModelDump.swift \
  "$TESTS"/Tests/VASTTests/VastAdsBuilderWrapperTest.swift \
  "$TESTS"/Tests/VASTTests/VastTimeOffsetTests.swift \
  "$TESTS"/Tests/PBMMRAIDCommandTest.swift \
  "$TESTS"/Utilities/PBMAssert.swift \
  "$TESTS"/Tests/Prebid/PBMORTBTest.swift

# SkadnUtilities, a helper of PBMORTBTest, is in a file that needs StoreKit. Its first half doesn't.
{
  printf 'import Foundation\n@testable import PrebidMobile\n\n'
  sed -n '/^class SkadnUtilities /,/^    @available/p' "$TESTS/Tests/SkadnParametersManagerTest.swift" | sed '$d'
  echo '}'
} > "$PKG/Tests/PrebidMobileTests/SDK/SkadnUtilities.swift"

# The tests compare numbers as text, and Linux writes some of them differently: 5.0 for 5, 0.099 for 0.099000000000000005.
sed -i.bak -E 's/return "\\\(value\)"/return appleText(value)/; s/map \{ "\\\(\$0\)" \}/map(appleText)/' \
  "$PKG/Tests/PrebidMobileTests/SDK/VastModelDump.swift"
if [ "$(uname)" = Linux ]; then
  sed -i.bak 's/0\.099000000000000005/0.099/g' "$PKG/Tests/PrebidMobileTests/SDK/PBMORTBTest.swift"
fi
rm -f "$PKG"/{Sources/PrebidMobile,Tests/PrebidMobileTests}/SDK/*.bak
BASH
COPY --chmod=755 <<'BASH' /usr/local/bin/prebid-portable-test
#!/bin/bash
# Usage: prebid-portable-test [swift test options], for example --filter VastParserParityTests
set -euo pipefail
prebid-portable-sync
exec swift test --package-path /opt/prebid-portable "$@"
BASH

# The build must succeed. A failing test does not abort it.
RUN prebid-portable-sync && swift build --build-tests
RUN prebid-portable-test || echo "WARNING: some tests failed"

WORKDIR /src
