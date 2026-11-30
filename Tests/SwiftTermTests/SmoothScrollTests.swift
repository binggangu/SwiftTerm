import Testing
@testable import SwiftTerm

#if os(macOS)
import AppKit

/// macOS pixel-granular scrollback scrolling (sub-row offset).
struct SmoothScrollTests {
    private func makeScrolledView(lines: Int = 200) -> (TerminalView, CGFloat) {
        let view = TerminalView(frame: CGRect(x: 0, y: 0, width: 640, height: 320))
        let text = (0..<lines).map { "line \($0)" }.joined(separator: "\r\n")
        view.terminal.feed(text: text)
        return (view, view.cellDimension.height)
    }

    private func maxRow(_ view: TerminalView) -> Int {
        let buffer = view.terminal.displayBuffer
        return max(0, buffer.lines.count - buffer.rows)
    }

    @Test func fractionalScrollKeepsSubRowOffset() {
        let (view, h) = makeScrolledView()
        let bottom = maxRow(view)
        #expect(view.terminal.displayBuffer.yDisp == bottom)

        view.smoothScroll(by: h / 2, cellHeight: h)
        #expect(view.terminal.displayBuffer.yDisp == bottom)
        #expect(abs(view.effectiveSubRowOffset - h / 2) <= 1)
        // Resting between rows on the last page counts as scrolled back.
        #expect(view.terminal.userScrolling)

        view.smoothScroll(by: h, cellHeight: h)
        #expect(view.terminal.displayBuffer.yDisp == bottom - 1)
        #expect(abs(view.effectiveSubRowOffset - h / 2) <= 1)
    }

    @Test func wholeRowScrollLandsOnGrid() {
        let (view, h) = makeScrolledView()
        let bottom = maxRow(view)
        view.smoothScroll(by: h * 3, cellHeight: h)
        #expect(view.terminal.displayBuffer.yDisp == bottom - 3)
        #expect(view.effectiveSubRowOffset == 0)
    }

    @Test func scrollingBackToBottomResumesFollowingOutput() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h * 2.5, cellHeight: h)
        #expect(view.terminal.userScrolling)
        view.smoothScroll(by: -h * 100, cellHeight: h)
        #expect(view.terminal.displayBuffer.yDisp == maxRow(view))
        #expect(view.effectiveSubRowOffset == 0)
        #expect(!view.terminal.userScrolling)
    }

    @Test func scrollingPastTopClampsToFirstRow() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h * 10_000, cellHeight: h)
        #expect(view.terminal.displayBuffer.yDisp == 0)
        #expect(view.effectiveSubRowOffset == 0)
    }

    @Test func explicitScrollToResetsOffset() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h * 4.5, cellHeight: h)
        #expect(view.effectiveSubRowOffset > 0)
        view.scrollTo(row: 10)
        #expect(view.terminal.displayBuffer.yDisp == 10)
        #expect(view.effectiveSubRowOffset == 0)
    }

    @Test func absolutePositionOnSameRowResetsOffset() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h / 2, cellHeight: h)
        #expect(view.effectiveSubRowOffset > 0)
        view.scroll(toPosition: 1)
        #expect(view.effectiveSubRowOffset == 0)
        #expect(!view.terminal.userScrolling)
    }

    @Test func outputWhileOffsetKeepsViewport() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h * 5.5, cellHeight: h)
        let yDisp = view.terminal.displayBuffer.yDisp
        let offset = view.effectiveSubRowOffset
        view.terminal.feed(text: "\r\nmore\r\nmore\r\nmore")
        #expect(view.terminal.displayBuffer.yDisp == yDisp)
        #expect(view.effectiveSubRowOffset == offset)
    }

    @Test func mouseHitAccountsForOffset() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h * 5.5, cellHeight: h)
        let yDisp = view.terminal.displayBuffer.yDisp
        let offset = view.effectiveSubRowOffset
        #expect(offset > 1)
        // Inside the strip of the row above yDisp that peeks in at the top.
        let top = view.calculateMouseHit(at: CGPoint(x: 5, y: view.frame.height - offset / 2))
        #expect(top.grid.row == yDisp - 1)
        // Just below that strip is the first full row.
        let first = view.calculateMouseHit(at: CGPoint(x: 5, y: view.frame.height - offset - 1))
        #expect(first.grid.row == yDisp)
    }

    @Test func disablingSmoothScrollingDropsOffset() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h / 2, cellHeight: h)
        #expect(view.effectiveSubRowOffset > 0)
        view.smoothScrolling = false
        #expect(view.effectiveSubRowOffset == 0)
        #expect(!view.terminal.userScrolling)
    }

    @Test func alternateScreenIgnoresOffset() {
        let (view, h) = makeScrolledView()
        view.smoothScroll(by: h * 3.5, cellHeight: h)
        #expect(view.effectiveSubRowOffset > 0)
        view.terminal.feed(text: "\u{1b}[?1049h")
        #expect(view.effectiveSubRowOffset == 0)
    }
}
#endif
