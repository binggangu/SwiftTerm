import Testing
@testable import SwiftTerm

#if os(macOS)
import AppKit

/// Nebula patches: SGR 2 keeps 70 % of the foreground, and bold promotes
/// ANSI 0–7 (including 7) to their bright variants.
struct DimAndBoldColorTests {
    private func components(_ color: NSColor) -> (CGFloat, CGFloat, CGFloat) {
        let c = color.usingColorSpace(.sRGB)!
        return (c.redComponent, c.greenComponent, c.blueComponent)
    }

    @Test func dimKeepsSeventyPercentOfForeground() {
        let fg = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        let bg = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        let (r, g, b) = components(fg.dimmedColor(towards: bg))
        #expect(abs(r - 0.7) < 0.001)
        #expect(abs(g - 0.7) < 0.001)
        #expect(abs(b - 0.7) < 0.001)
    }

    @Test func boldWhitePromotesToBrightWhite() {
        let view = TerminalView(frame: CGRect(x: 0, y: 0, width: 320, height: 160))
        let palette = (0..<16).map { i in SwiftTerm.Color(red: UInt16(i) * 1000, green: 0, blue: 0) }
        view.installColors(palette)
        let boldWhite = view.mapColor(color: .ansi256(code: 7), isFg: true, isBold: true)
        let brightWhite = view.mapColor(color: .ansi256(code: 15), isFg: true, isBold: false)
        let plainWhite = view.mapColor(color: .ansi256(code: 7), isFg: true, isBold: false)
        #expect(boldWhite == brightWhite)
        #expect(plainWhite != brightWhite)
        let boldBlack = view.mapColor(color: .ansi256(code: 0), isFg: true, isBold: true)
        #expect(boldBlack == view.mapColor(color: .ansi256(code: 8), isFg: true, isBold: false))
    }
}
#endif
