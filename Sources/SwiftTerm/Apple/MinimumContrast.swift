//
//  MinimumContrast.swift
//
// Nebula patch: optional minimum foreground/background contrast, similar to
// iTerm2's "Minimum contrast". Pastel themes make light text on colored
// backgrounds (e.g. `ls` setuid entries, `\e[37;44m`) nearly unreadable; the
// foreground is nudged toward white or black until the WCAG contrast ratio
// reaches the requested target.
//
#if os(macOS) || os(iOS) || os(visionOS)
import Foundation
import CoreGraphics

/// sRGB components in 0...1.
struct ContrastRGB: Equatable {
    var r: Double
    var g: Double
    var b: Double

    static let white = ContrastRGB(r: 1, g: 1, b: 1)
    static let black = ContrastRGB(r: 0, g: 0, b: 0)

    var relativeLuminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    func mixed(toward other: ContrastRGB, amount k: Double) -> ContrastRGB {
        ContrastRGB(r: r + (other.r - r) * k, g: g + (other.g - g) * k, b: b + (other.b - b) * k)
    }

    static func contrastRatio(_ a: ContrastRGB, _ b: ContrastRGB) -> Double {
        let la = a.relativeLuminance, lb = b.relativeLuminance
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}

enum MinimumContrast {
    /// SGR 2 cells use a reduced target so dim text stays visibly fainter.
    static let dimTargetFactor = 2.0 / 3.0

    /// Returns `fg` adjusted so that its contrast against `bg` is at least
    /// `target`. Identical colors are left alone (deliberately concealed
    /// text); targets <= 1 disable the adjustment.
    static func ensure(fg: ContrastRGB, bg: ContrastRGB, target: Double) -> ContrastRGB {
        guard target > 1, fg != bg, ContrastRGB.contrastRatio(fg, bg) < target else {
            return fg
        }
        // Smallest mix amount toward each extreme that reaches the target; the
        // direction needing less change keeps the most of the original hue.
        func minimalMix(toward extreme: ContrastRGB) -> Double? {
            guard ContrastRGB.contrastRatio(extreme, bg) >= target else { return nil }
            var lo = 0.0, hi = 1.0
            for _ in 0..<16 {
                let mid = (lo + hi) / 2
                if ContrastRGB.contrastRatio(fg.mixed(toward: extreme, amount: mid), bg) >= target {
                    hi = mid
                } else {
                    lo = mid
                }
            }
            return hi
        }
        let toWhite = minimalMix(toward: .white)
        let toBlack = minimalMix(toward: .black)
        switch (toWhite, toBlack) {
        case let (w?, b?):
            return w <= b ? fg.mixed(toward: .white, amount: w) : fg.mixed(toward: .black, amount: b)
        case let (w?, nil):
            return fg.mixed(toward: .white, amount: w)
        case let (nil, b?):
            return fg.mixed(toward: .black, amount: b)
        case (nil, nil):
            return ContrastRGB.contrastRatio(.white, bg) >= ContrastRGB.contrastRatio(.black, bg) ? .white : .black
        }
    }

    static func ensure(fg: TTColor, bg: TTColor, target: CGFloat) -> TTColor {
        guard target > 1,
              let f = components(fg),
              let b = components(bg) else {
            return fg
        }
        let adjusted = ensure(fg: f.rgb, bg: b.rgb, target: Double(target))
        if adjusted == f.rgb {
            return fg
        }
        return TTColor.make(red: CGFloat(adjusted.r), green: CGFloat(adjusted.g), blue: CGFloat(adjusted.b), alpha: f.alpha)
    }

    private static func components(_ color: TTColor) -> (rgb: ContrastRGB, alpha: CGFloat)? {
        #if os(macOS)
        guard let c = color.usingColorSpace(.sRGB) else { return nil }
        #else
        let c = color
        #endif
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (ContrastRGB(r: Double(r), g: Double(g), b: Double(b)), a)
    }
}
#endif
