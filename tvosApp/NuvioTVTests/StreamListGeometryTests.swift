import XCTest
import SwiftUI
@testable import NuvioTV

/// Sources that arrive late go in above the focused stream; the list keeps that stream where it
/// was on screen, and a Select right after another stream came under the focus is ignored.
@MainActor
final class StreamListGeometryTests: XCTestCase {
    private func geometry(visibleHeight: CGFloat = 720) -> StreamListGeometry {
        let geometry = StreamListGeometry()
        geometry.visibleHeight = visibleHeight
        return geometry
    }

    /// Where the scroll view puts a row's top for an anchor: the row's anchor point on the
    /// visible area's.
    private func top(for anchor: UnitPoint, height: CGFloat, in visibleHeight: CGFloat) -> CGFloat {
        anchor.y * (visibleHeight - height)
    }

    func testTheAnchorLeavesTheRowWhereItIs() {
        let anchor = StreamListGeometry.anchor(placingRowAt: 28, height: 224, in: 720)
        XCTAssertEqual(top(for: anchor, height: 224, in: 720), 28, accuracy: 0.001)
        let lower = StreamListGeometry.anchor(placingRowAt: 375, height: 224, in: 720)
        XCTAssertEqual(top(for: lower, height: 224, in: 720), 375, accuracy: 0.001)
    }

    func testARowTallerThanTheListIsHeldByItsTop() {
        XCTAssertEqual(StreamListGeometry.anchor(placingRowAt: 40, height: 800, in: 720), .top)
    }

    func testAHeldRowIsKeptInsideTheList() {
        let list = geometry()
        let above = list.hold("a", at: -50, height: 224)
        XCTAssertEqual(list.held?.minY, 0)
        XCTAssertEqual(top(for: above, height: 224, in: 720), 0, accuracy: 0.001)
        let below = list.hold("a", at: 600, height: 224)
        XCTAssertEqual(list.held?.minY, 496)
        XCTAssertEqual(top(for: below, height: 224, in: 720), 496, accuracy: 0.001)
    }

    func testAMovedRowIsPutBack() {
        let list = geometry()
        let now = Date()
        _ = list.hold("a", at: 28, height: 224, now: now)
        let moved = CGRect(x: 0, y: -10, width: 1000, height: 224)
        let anchor = list.correction(for: "a", at: moved, focused: "a", now: now.addingTimeInterval(0.01))
        XCTAssertEqual(anchor.map { top(for: $0, height: 224, in: 720) } ?? .nan, 28, accuracy: 0.001)
    }

    func testARowThatStayedOrAnotherRowIsLeftAlone() {
        let list = geometry()
        let now = Date()
        _ = list.hold("a", at: 28, height: 224, now: now)
        let inPlace = CGRect(x: 0, y: 28.2, width: 1000, height: 224)
        XCTAssertNil(list.correction(for: "a", at: inPlace, focused: "a", now: now))
        let other = CGRect(x: 0, y: 300, width: 1000, height: 224)
        XCTAssertNil(list.correction(for: "b", at: other, focused: "a", now: now))
        XCTAssertNotNil(list.held)
    }

    func testTheHoldEndsWhenTheViewerMovesOn() {
        let list = geometry()
        let now = Date()
        _ = list.hold("a", at: 28, height: 224, now: now)
        let moved = CGRect(x: 0, y: 252, width: 1000, height: 224)
        XCTAssertNil(list.correction(for: "a", at: moved, focused: "b", now: now))
        XCTAssertNil(list.held)
    }

    func testTheHoldEndsAfterAMoment() {
        let list = geometry()
        let now = Date()
        _ = list.hold("a", at: 28, height: 224, now: now)
        let moved = CGRect(x: 0, y: -10, width: 1000, height: 224)
        let later = now.addingTimeInterval(StreamListGeometry.holdDuration + 0.01)
        XCTAssertNil(list.correction(for: "a", at: moved, focused: "a", now: later))
        XCTAssertNil(list.held)
    }

    func testASelectRightAfterAnotherStreamCameUnderTheFocusIsIgnored() {
        let list = geometry()
        let now = Date()
        XCTAssertFalse(list.ignoresSelect(now: now))
        list.ignoreSelect(now: now)
        XCTAssertTrue(list.ignoresSelect(now: now.addingTimeInterval(0.2)))
        XCTAssertFalse(list.ignoresSelect(now: now.addingTimeInterval(StreamListGeometry.selectPause + 0.01)))
    }
}
