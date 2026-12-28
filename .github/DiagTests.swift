import XCTest
#if canImport(FoundationXML)
import FoundationXML
#endif
@testable import PrebidMobile
final class DiagTests: XCTestCase {
    func testBrokenDocuments() {
        let ad = "<Ad id=\"1\"><InLine><AdSystem>S</AdSystem></InLine></Ad>"
        let docs: [(String, String)] = [
            ("valid", "<VAST version=\"3.0\">\(ad)</VAST>"),
            ("undeclared prefix", "<VAST version=\"3.0\">\(ad)<x:Ext a=\"1\"/></VAST>"),
            ("undeclared attribute prefix", "<VAST version=\"3.0\" xsi:noNamespaceSchemaLocation=\"vast.xsd\">\(ad)</VAST>"),
            ("relative namespace", "<VAST version=\"3.0\" xmlns=\"vast\">\(ad)</VAST>"),
            ("unknown entity", "<VAST version=\"3.0\"><Ad id=\"1\"><InLine><AdSystem>S&nbsp;</AdSystem></InLine></Ad></VAST>"),
            ("bare ampersand", "<VAST version=\"3.0\"><Ad id=\"1\"><InLine><AdSystem>http://a/?b=1&c=2</AdSystem></InLine></Ad></VAST>"),
            ("duplicate attribute", "<VAST version=\"3.0\" version=\"2.0\">\(ad)</VAST>"),
            ("unquoted attribute", "<VAST version=3.0>\(ad)</VAST>"),
            ("control character", "<VAST version=\"3.0\"><Ad id=\"1\"><InLine><AdSystem>S\u{1}</AdSystem></InLine></Ad></VAST>"),
            ("trailing text", "<VAST version=\"3.0\">\(ad)</VAST>junk"),
            ("trailing element", "<VAST version=\"3.0\">\(ad)</VAST><b/>"),
            ("leading space", " <VAST version=\"3.0\">\(ad)</VAST>"),
            ("mismatched", "<VAST version=\"3.0\"><Ad id=\"1\"><InLine><AdSystem>S</Ad></VAST>"),
            ("truncated", "<VAST version=\"3.0\"><Ad id=\"1\"><InLine>"),
            ("wrong encoding", "<?xml version=\"1.0\" encoding=\"UTF-16\"?><VAST version=\"3.0\">\(ad)</VAST>"),
            ("unknown encoding", "<?xml version=\"1.0\" encoding=\"nope\"?><VAST version=\"3.0\">\(ad)</VAST>"),
            ("byte-order mark", "\u{FEFF}<VAST version=\"3.0\">\(ad)</VAST>"),
            ("undeclared prefix, then truncated", "<VAST version=\"3.0\"><x:Ext/><Ad id=\"1\"><InLine>"),
            ("mismatched, then undeclared prefix", "<VAST version=\"3.0\"><Ad id=\"1\"></Bd><x:Ext/></Ad></VAST>"),
            ("empty", ""), ("short", "<a>"),
        ]
        for (name, text) in docs {
            let response = VastParser().parseAdsResponse(Data(text.utf8))
            let raw = XMLParser(data: Data(text.utf8)); let ok = raw.parse()
            print("DIAG \(name): sdk=\(response.map { "ads \($0.vastAbstractAds.count)" } ?? "nil")\nRAW \(name): parse=\(ok) error=\(raw.parserError.map { "\(($0 as NSError).code)" } ?? "nil")")
        }
    }
}
