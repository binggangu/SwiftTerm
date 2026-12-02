import Testing
@testable import SwiftTerm

#if os(macOS)
import AppKit

/// Nebula patch: optional minimum foreground/background contrast.
struct MinimumContrastTests {
    private let esc = "\u{1b}"

    private func rgb(_ hex: UInt32) -> ContrastRGB {
        ContrastRGB(r: Double((hex >> 16) & 0xFF) / 255, g: Double((hex >> 8) & 0xFF) / 255, b: Double(hex & 0xFF) / 255)
    }

    private func contrast(_ a: NSColor, _ b: NSColor) -> Double {
        func c(_ x: NSColor) -> ContrastRGB {
            let s = x.usingColorSpace(.sRGB)!
            return ContrastRGB(r: Double(s.redComponent), g: Double(s.greenComponent), b: Double(s.blueComponent))
        }
        return ContrastRGB.contrastRatio(c(a), c(b))
    }

    @Test func pureFunctionReachesTarget() {
        let fg = rgb(0xD6DEEB), bg = rgb(0x82AAFF)
        #expect(ContrastRGB.contrastRatio(fg, bg) < 2)
        let adjusted = MinimumContrast.ensure(fg: fg, bg: bg, target: 4.5)
        #expect(ContrastRGB.contrastRatio(adjusted, bg) >= 4.5)
    }

    @Test func readableAndIdenticalColorsUntouched() {
        let fg = rgb(0xFFFFFF), bg = rgb(0x011627)
        #expect(MinimumContrast.ensure(fg: fg, bg: bg, target: 4.5) == fg)
        let same = rgb(0x336699)
        #expect(MinimumContrast.ensure(fg: same, bg: same, target: 4.5) == same)
        let low = rgb(0xD6DEEB), lowBg = rgb(0x82AAFF)
        #expect(MinimumContrast.ensure(fg: low, bg: lowBg, target: 1) == low)
    }

    private func makeView(palette: [UInt32]) -> TerminalView {
        let view = TerminalView(frame: CGRect(x: 0, y: 0, width: 320, height: 160))
        view.nativeBackgroundColor = NSColor(srgbRed: 0x01 / 255, green: 0x16 / 255, blue: 0x27 / 255, alpha: 1)
        view.nativeForegroundColor = NSColor(srgbRed: 0xD6 / 255, green: 0xDE / 255, blue: 0xEB / 255, alpha: 1)
        view.installColors(palette.map { SwiftTerm.Color(red: UInt16(($0 >> 16) & 0xFF) * 257, green: UInt16(($0 >> 8) & 0xFF) * 257, blue: UInt16($0 & 0xFF) * 257) })
        return view
    }

    private let pastel: [UInt32] = [
        0x0B2942, 0xEF5350, 0x9CCC65, 0xF2B866, 0x82AAFF, 0xB78AE6, 0x5FC9B6, 0xBEC5D4,
        0x6B8399, 0xFF7A85, 0xC9F18C, 0xFFE59A, 0xA8CCFF, 0xE0BFFF, 0xA8F2E4, 0xFFFFFF,
    ]

    private func colors(_ view: TerminalView, sgr: String) -> (NSColor, NSColor) {
        view.terminal.feed(text: "\(esc)[\(sgr)mX\(esc)[0m\r\n")
        let row = view.terminal.buffer.y - 1
        let cell = TerminalTestHarness.charData(buffer: view.terminal.buffer, row: row, col: 0)!
        let attrs = view.getAttributes(cell.attribute, withUrl: false)!
        return (attrs[.foregroundColor] as! NSColor, attrs[.backgroundColor] as! NSColor)
    }

    @Test func disabledByDefault() {
        let view = makeView(palette: pastel)
        #expect(view.minimumContrast == 1)
        let (fg, bg) = colors(view, sgr: "37;44")
        #expect(contrast(fg, bg) < 2)
    }

    @Test func lightTextOnColoredBackgroundIsAdjusted() {
        let view = makeView(palette: pastel)
        view.minimumContrast = 4.5
        let (fg, bg) = colors(view, sgr: "37;44")
        #expect(contrast(fg, bg) >= 4.5)
    }

    @Test func dimCellsUseReducedTarget() {
        let view = makeView(palette: pastel)
        view.minimumContrast = 4.5
        let (fg, bg) = colors(view, sgr: "2;37;44")
        let ratio = contrast(fg, bg)
        #expect(ratio >= 3.0)
        #expect(ratio < 4.5)
    }

    @Test func changingTargetInvalidatesCache() {
        let view = makeView(palette: pastel)
        let (before, bg) = colors(view, sgr: "37;44")
        #expect(contrast(before, bg) < 2)
        view.minimumContrast = 4.5
        let row = view.terminal.buffer.y - 1
        let cell = TerminalTestHarness.charData(buffer: view.terminal.buffer, row: row, col: 0)!
        let attrs = view.getAttributes(cell.attribute, withUrl: false)!
        #expect(contrast(attrs[.foregroundColor] as! NSColor, bg) >= 4.5)
    }
}
#endif
