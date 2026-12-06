import CoreGraphics
import Foundation
import XCTest

final class MultiTouchGeometryTests: XCTestCase {
    private let iPhoneFrame = CGRect(x: 0, y: 0, width: 402, height: 874)

    func testPinchZoomInDefaultsUseAppFrameCenterAndSymmetricRadialPaths() throws {
        let args = ForyGestureArgs(kind: "pinch", scale: 2.0)
        let plan = try MultiTouchPlanner.plan(args: args, appFrame: iPhoneFrame)

        XCTAssertEqual(plan.paths.count, 2)
        XCTAssertEqual(plan.payload.fingerCount, 2)
        XCTAssertEqual(plan.payload.center?.x ?? 0, 201, accuracy: 0.01)
        XCTAssertEqual(plan.payload.center?.y ?? 0, 437, accuracy: 0.01)
        XCTAssertEqual(plan.payload.spread, 140, accuracy: 0.01)
        XCTAssertEqual(plan.payload.endSpread, 280, accuracy: 0.01)
        XCTAssertEqual(plan.payload.angle, 45, accuracy: 0.01)
        XCTAssertEqual(plan.payload.duration, 0.4, accuracy: 0.001)
        XCTAssertEqual(plan.payload.hold, 0.07, accuracy: 0.001)
        XCTAssertEqual(plan.payload.steps, 25)

        let p0 = plan.paths[0]
        let p1 = plan.paths[1]
        XCTAssertEqual(p0.waypoints.count, 27) // touch-down + dwell + 25 steps
        XCTAssertEqual(p1.waypoints.count, 27)
        XCTAssertEqual(p0.waypoints[0].offset, 0.0)
        XCTAssertEqual(p1.waypoints[0].offset, 0.0)
        XCTAssertEqual(p0.waypoints[1].offset, 0.03, accuracy: 0.0001)
        XCTAssertEqual(p1.waypoints[1].offset, 0.03, accuracy: 0.0001)
        XCTAssertEqual(p0.liftOffset, 0.50, accuracy: 0.0001)
        XCTAssertEqual(p1.liftOffset, 0.50, accuracy: 0.0001)

        // Verify strictly monotonic offsets and midpoint symmetry across all waypoints
        for i in 0..<p0.waypoints.count {
            let a = p0.waypoints[i]
            let b = p1.waypoints[i]
            XCTAssertEqual(a.offset, b.offset, accuracy: 1e-9)
            if i > 0 {
                XCTAssertGreaterThan(a.offset, p0.waypoints[i - 1].offset)
            }
            XCTAssertEqual((a.point.x + b.point.x) / 2.0, 201, accuracy: 0.01)
            XCTAssertEqual((a.point.y + b.point.y) / 2.0, 437, accuracy: 0.01)
        }
        let startDist = hypot(
            p1.waypoints[0].point.x - p0.waypoints[0].point.x,
            p1.waypoints[0].point.y - p0.waypoints[0].point.y
        )
        let endDist = hypot(
            p1.waypoints.last!.point.x - p0.waypoints.last!.point.x,
            p1.waypoints.last!.point.y - p0.waypoints.last!.point.y
        )
        XCTAssertEqual(startDist, 140, accuracy: 0.01)
        XCTAssertEqual(endDist, 280, accuracy: 0.01)
    }

    func testPinchZoomOutAndExplicitZeroAngle() throws {
        let args = ForyGestureArgs(kind: "pinch", scale: 0.25, angle: 0, hasAngle: true)
        let plan = try MultiTouchPlanner.plan(args: args, appFrame: iPhoneFrame)

        XCTAssertEqual(plan.payload.angle, 0, accuracy: 0.001)
        XCTAssertEqual(plan.payload.spread, 280, accuracy: 0.01)
        XCTAssertEqual(plan.payload.endSpread, 70, accuracy: 0.01)
        // Angle 0 means purely horizontal fingers at y = 437
        XCTAssertEqual(plan.paths[0].waypoints[0].point.y, 437, accuracy: 0.01)
        XCTAssertEqual(plan.paths[1].waypoints[0].point.y, 437, accuracy: 0.01)
    }

    func testPinchAutoFitsLargeScaleWithinSafeBoundsAndRejectsInvalidExplicitSpread() throws {
        // scale 4.0 with default zoom-in spread 140 would need 560pt > safe width along 45deg (523pt),
        // so omitted spread auto-fits while keeping exact 4.0 ratio.
        let autoFit = try MultiTouchPlanner.plan(
            args: ForyGestureArgs(kind: "pinch", scale: 4.0),
            appFrame: iPhoneFrame
        )
        XCTAssertEqual(autoFit.payload.endSpread / autoFit.payload.spread, 4.0, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(autoFit.payload.spread, 20.0)
        for path in autoFit.paths {
            for wp in path.waypoints {
                XCTAssertGreaterThanOrEqual(wp.point.x, 15.99)
                XCTAssertLessThanOrEqual(wp.point.x, 402 - 15.99)
            }
        }

        // Explicit spread exceeding bounds is rejected
        XCTAssertThrowsError(try MultiTouchPlanner.plan(
            args: ForyGestureArgs(kind: "pinch", scale: 2.0, spread: 300),
            appFrame: iPhoneFrame
        ))
        // Explicit spread < 20pt is rejected
        XCTAssertThrowsError(try MultiTouchPlanner.plan(
            args: ForyGestureArgs(kind: "pinch", scale: 2.0, spread: 10),
            appFrame: iPhoneFrame
        ))
    }

    func testTwoFingerPanUsesOrthogonalConstantSeparation() throws {
        let args = ForyGestureArgs(kind: "pan", spread: 100, duration: 0.35, hold: 0.07)
        let from = CGPoint(x: 180, y: 450)
        let to = CGPoint(x: 270, y: 360)
        let plan = try MultiTouchPlanner.plan(
            args: args,
            appFrame: iPhoneFrame,
            resolvedFrom: from,
            resolvedTo: to
        )

        XCTAssertEqual(plan.paths.count, 2)
        XCTAssertEqual(plan.payload.spread, 100, accuracy: 0.01)
        let p0 = plan.paths[0]
        let p1 = plan.paths[1]
        let moveDx = to.x - from.x
        let moveDy = to.y - from.y

        for i in 0..<p0.waypoints.count {
            let a = p0.waypoints[i].point
            let b = p1.waypoints[i].point
            let sepX = b.x - a.x
            let sepY = b.y - a.y
            // Constant separation of 100pt
            XCTAssertEqual(hypot(sepX, sepY), 100, accuracy: 0.01)
            // Orthogonal to motion vector (dot product == 0)
            XCTAssertEqual(sepX * moveDx + sepY * moveDy, 0, accuracy: 0.01)
        }
        // Midpoint travels from `from` to `to`
        XCTAssertEqual((p0.waypoints[0].point.x + p1.waypoints[0].point.x) / 2.0, from.x, accuracy: 0.01)
        XCTAssertEqual((p0.waypoints[0].point.y + p1.waypoints[0].point.y) / 2.0, from.y, accuracy: 0.01)
        XCTAssertEqual((p0.waypoints.last!.point.x + p1.waypoints.last!.point.x) / 2.0, to.x, accuracy: 0.01)
        XCTAssertEqual((p0.waypoints.last!.point.y + p1.waypoints.last!.point.y) / 2.0, to.y, accuracy: 0.01)
    }

    func testRotateTracesStrictCircularArcForBothClockwiseAndCounterClockwise() throws {
        let args = ForyGestureArgs(kind: "rotate", angle: 90, radius: 100, duration: 0.4, hold: 0.0)
        let plan = try MultiTouchPlanner.plan(args: args, appFrame: iPhoneFrame)

        XCTAssertEqual(plan.paths.count, 2)
        // max(12, ceil(90/6)=15, round(400/16)=25) == 25
        XCTAssertEqual(plan.payload.steps, 25)
        XCTAssertEqual(plan.paths[0].liftOffset, 0.43, accuracy: 0.0001) // hold == 0

        let center = CGPoint(x: 201, y: 437)
        for path in plan.paths {
            for wp in path.waypoints {
                let dist = hypot(wp.point.x - center.x, wp.point.y - center.y)
                XCTAssertEqual(dist, 100.0, accuracy: 0.001)
            }
        }
        // Finger 0 starts at (301, 437) and rotates +90deg clockwise (screen +Y down) to (201, 537)
        XCTAssertEqual(plan.paths[0].waypoints[0].point.x, 301, accuracy: 0.01)
        XCTAssertEqual(plan.paths[0].waypoints[0].point.y, 437, accuracy: 0.01)
        XCTAssertEqual(plan.paths[0].waypoints.last!.point.x, 201, accuracy: 0.01)
        XCTAssertEqual(plan.paths[0].waypoints.last!.point.y, 537, accuracy: 0.01)

        // Large angle increases step count to ceil(|angle|/6)
        let bigTurn = try MultiTouchPlanner.plan(
            args: ForyGestureArgs(kind: "rotate", angle: -180, radius: 80, duration: 0.2),
            appFrame: iPhoneFrame
        )
        XCTAssertEqual(bigTurn.payload.steps, 30) // ceil(180/6) = 30 > round(200/16)=13
    }

    func testDragSupportsStartHoldAndSingleFingerTiming() throws {
        let args = ForyGestureArgs(kind: "drag", duration: 0.35, startHold: 0.5, hold: 0.1, steps: 15)
        let from = CGPoint(x: 60, y: 120)
        let to = CGPoint(x: 260, y: 420)
        let plan = try MultiTouchPlanner.plan(
            args: args,
            appFrame: iPhoneFrame,
            resolvedFrom: from,
            resolvedTo: to
        )

        XCTAssertEqual(plan.paths.count, 1)
        XCTAssertEqual(plan.payload.fingerCount, 1)
        let path = plan.paths[0]
        XCTAssertEqual(path.waypoints.count, 17) // touch-down + startHold + 15 moves
        XCTAssertEqual(path.waypoints[0].offset, 0.0)
        XCTAssertEqual(path.waypoints[1].offset, 0.53, accuracy: 0.0001)
        XCTAssertEqual(path.waypoints[1].point.x, from.x, accuracy: 0.001)
        XCTAssertEqual(path.waypoints[1].point.y, from.y, accuracy: 0.001)
        XCTAssertEqual(path.waypoints.last!.offset, 0.88, accuracy: 0.0001)
        XCTAssertEqual(path.waypoints.last!.point.x, to.x, accuracy: 0.001)
        XCTAssertEqual(path.waypoints.last!.point.y, to.y, accuracy: 0.001)
        XCTAssertEqual(path.liftOffset, 0.98, accuracy: 0.0001)
    }
}
