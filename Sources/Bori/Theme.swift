import AppKit
import SwiftUI

enum Theme {
    static let ink = Color(red: 0.29, green: 0.23, blue: 0.38)
    static let paper = Color(red: 1.0, green: 0.985, blue: 0.95)
    static let accent = Color(red: 1.0, green: 0.62, blue: 0.54)

    static let resources: URL = {
        let bundled = Bundle.main.resourceURL
        if let b = bundled, FileManager.default.fileExists(atPath: b.appendingPathComponent("Characters").path) { return b }
        return URL(fileURLWithPath: "Resources") // swift run
    }()

    /// Resources/Fonts에 있는 첫 글꼴. 없으면 시스템 둥근 글꼴을 쓴다.
    private static let fontName: String? = {
        let dir = resources.appendingPathComponent("Fonts")
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for f in files.sorted(by: { $0.path < $1.path }) where ["ttf", "otf"].contains(f.pathExtension.lowercased()) {
            CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil)
            if let d = (CTFontManagerCreateFontDescriptorsFromURL(f as CFURL) as? [CTFontDescriptor])?.first {
                return CTFontDescriptorCopyAttribute(d, kCTFontNameAttribute) as? String
            }
        }
        return nil
    }()

    static func font(_ size: CGFloat) -> Font {
        if let fontName { return .custom(fontName, fixedSize: size * 1.15) }
        return .system(size: size, weight: .bold, design: .rounded)
    }
}
