import UIKit
import XCTest

final class TouchEventTests: XCTestCase {
    func testTouchRecordsKeepEachInterfaceOrientationWithoutDispatching() throws {
        for orientation in [UIInterfaceOrientation.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight] {
            var error: NSError?
            let record = try XCTUnwrap(XCMakeTouchEventRecord(CGPoint(x: 140, y: 315), 0.08,
                "Tap", orientation.rawValue, nil, &error) as? NSObject)
            XCTAssertNil(error)
            XCTAssertEqual((record.value(forKey: "interfaceOrientation") as? NSNumber)?.intValue, orientation.rawValue)
            XCTAssertEqual((record.value(forKey: "eventPaths") as? [Any])?.count, 1)
        }
    }

    func testOrientedLongPressKeepsItsHoldDuration() throws {
        var error: NSError?
        let record = try XCTUnwrap(XCMakeTouchEventRecord(CGPoint(x: 140, y: 315), 0.6,
            "Long Press", UIInterfaceOrientation.landscapeRight.rawValue, nil, &error) as? NSObject)
        XCTAssertNil(error)
        XCTAssertEqual(try XCTUnwrap(record.value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.6, accuracy: 0.001)
    }

    func testTouchRecordKeepsExplicitDisplayAndOrientationThroughCoding() throws {
        for displayID in [UInt64(0), 3, 0x1_0000_0002] {
            var error: NSError?
            let record = try XCTUnwrap(XCMakeTouchEventRecord(CGPoint(x: 140, y: 315), 0.6,
                "Long Press", UIInterfaceOrientation.landscapeRight.rawValue, NSNumber(value: displayID), &error) as? NSObject)
            XCTAssertNil(error)
            let data = try NSKeyedArchiver.archivedData(withRootObject: record, requiringSecureCoding: true)
            let decoded = try XCTUnwrap(NSKeyedUnarchiver.unarchivedObject(ofClasses: [type(of: record)], from: data) as? NSObject)
            XCTAssertEqual((decoded.value(forKey: "displayID") as? NSNumber)?.uint64Value, displayID)
            XCTAssertEqual((decoded.value(forKey: "interfaceOrientation") as? NSNumber)?.intValue,
                           UIInterfaceOrientation.landscapeRight.rawValue)
            XCTAssertEqual((decoded.value(forKey: "eventPaths") as? [Any])?.count, 1)
            XCTAssertEqual(try XCTUnwrap(decoded.value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.6, accuracy: 0.001)
        }
    }

    func testMultiTouchRecordBuildsTwoSimultaneousPathsAndRoundTripsCoding() throws {
        let waypoints: [XCTouchWaypoint] = [
            // Finger 0
            XCTouchWaypoint(point: CGPoint(x: 150, y: 400), offset: 0.0),
            XCTouchWaypoint(point: CGPoint(x: 150, y: 400), offset: 0.03),
            XCTouchWaypoint(point: CGPoint(x: 100, y: 350), offset: 0.43),
            // Finger 1
            XCTouchWaypoint(point: CGPoint(x: 250, y: 500), offset: 0.0),
            XCTouchWaypoint(point: CGPoint(x: 250, y: 500), offset: 0.03),
            XCTouchWaypoint(point: CGPoint(x: 300, y: 550), offset: 0.43),
        ]
        let lengths: [UInt] = [3, 3]
        let liftOffsets: [Double] = [0.50, 0.50]

        var error: NSError?
        let record = try XCTUnwrap(XCMakeMultiTouchEventRecord(
            waypoints,
            lengths,
            liftOffsets,
            2,
            "Pinch",
            UIInterfaceOrientation.portrait.rawValue,
            NSNumber(value: UInt64(2)),
            &error
        ) as? NSObject)
        XCTAssertNil(error)
        XCTAssertEqual(try XCTUnwrap(record.value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.50, accuracy: 0.001)
        let paths = try XCTUnwrap(record.value(forKey: "eventPaths") as? [NSObject])
        XCTAssertEqual(paths.count, 2)
        XCTAssertEqual((paths[0].value(forKey: "index") as? NSNumber)?.intValue, 1)
        XCTAssertEqual((paths[1].value(forKey: "index") as? NSNumber)?.intValue, 2)
        XCTAssertEqual(try XCTUnwrap(paths[0].value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.50, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(paths[1].value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.50, accuracy: 0.001)

        // Secure coding round-trip preserves displayID, orientation, paths, and maximumOffset
        let data = try NSKeyedArchiver.archivedData(withRootObject: record, requiringSecureCoding: true)
        let decoded = try XCTUnwrap(NSKeyedUnarchiver.unarchivedObject(ofClasses: [type(of: record)], from: data) as? NSObject)
        XCTAssertEqual((decoded.value(forKey: "displayID") as? NSNumber)?.uint64Value, 2)
        XCTAssertEqual((decoded.value(forKey: "interfaceOrientation") as? NSNumber)?.intValue, UIInterfaceOrientation.portrait.rawValue)
        XCTAssertEqual((decoded.value(forKey: "eventPaths") as? [Any])?.count, 2)
        XCTAssertEqual(try XCTUnwrap(decoded.value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.50, accuracy: 0.001)
    }

    func testMultiTouchRecordAllowsZeroHoldLiftAtLastWaypointAndRejectsNonMonotonicOffsets() throws {
        let zeroHoldWaypoints: [XCTouchWaypoint] = [
            XCTouchWaypoint(point: CGPoint(x: 120, y: 300), offset: 0.0),
            XCTouchWaypoint(point: CGPoint(x: 120, y: 300), offset: 0.03),
            XCTouchWaypoint(point: CGPoint(x: 240, y: 300), offset: 0.38),
        ]
        var error: NSError?
        let dragRecord = try XCTUnwrap(XCMakeMultiTouchEventRecord(
            zeroHoldWaypoints, [3], [0.38], 1, "Drag",
            UIInterfaceOrientation.portrait.rawValue, nil, &error
        ) as? NSObject)
        XCTAssertNil(error)
        XCTAssertEqual(try XCTUnwrap(dragRecord.value(forKey: "maximumOffset") as? NSNumber).doubleValue, 0.38, accuracy: 0.001)

        // Non-monotonic move offset returns nil + NSError cleanly
        let badWaypoints: [XCTouchWaypoint] = [
            XCTouchWaypoint(point: CGPoint(x: 120, y: 300), offset: 0.0),
            XCTouchWaypoint(point: CGPoint(x: 180, y: 300), offset: 0.2),
            XCTouchWaypoint(point: CGPoint(x: 240, y: 300), offset: 0.1),
        ]
        var badError: NSError?
        let badRecord = XCMakeMultiTouchEventRecord(
            badWaypoints, [3], [0.3], 1, "Bad",
            UIInterfaceOrientation.portrait.rawValue, nil, &badError
        )
        XCTAssertNil(badRecord)
        XCTAssertNotNil(badError)
    }
}
