import XCTest

struct RawPointerWaypoint: Equatable {
    let point: CGPoint
    let offset: Double
}

struct RawPointerTouchPath: Equatable {
    let waypoints: [RawPointerWaypoint]
    let liftOffset: Double
}

enum RawPointerEvent {
    case tap(CGPoint)
    case longPress(CGPoint, duration: Double)
    case drag(start: XCUICoordinate, end: XCUICoordinate, pressDuration: Double, velocity: Double, holdDuration: Double)
    case multiTouch(paths: [RawPointerTouchPath], name: String)
}

enum RawPointer {
    static func origin(app: XCUIApplication, displayContext: XCDisplayContext? = nil) throws -> XCUICoordinate {
        if let context = try resolveDisplay(app: app, existing: displayContext) {
            var error: NSError?
            guard let window = XCDisplayWindow(context, &error) else {
                throw DriverError.gestureFailed(error?.localizedDescription ?? "Active display window is unavailable")
            }
            let frame = context.windowFrame
            return window.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: -frame.minX, dy: -frame.minY))
        }
        return app.coordinate(withNormalizedOffset: .zero)
    }

    private static func resolveDisplay(app: XCUIApplication, existing: XCDisplayContext?) throws -> XCDisplayContext? {
        if let existing { return existing }
        guard XCHasMultipleDisplays() else { return nil }
        var error: NSError?
        guard let context = XCResolveDisplayContext(app, nil, &error) else {
            throw DriverError.gestureFailed(error?.localizedDescription ?? "Active display is unavailable")
        }
        return context
    }

    private static func touchPoint(_ point: CGPoint, app: XCUIApplication,
                                   displayContext: XCDisplayContext?) throws -> (CGPoint, NSNumber?) {
        guard let context = try resolveDisplay(app: app, existing: displayContext) else {
            return (app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: point.x, dy: point.y)).screenPoint, nil)
        }
        var error: NSError?
        var screenPoint = CGPoint.zero
        guard let orientation = app.value(forKey: "interfaceOrientation") as? NSNumber,
              XCDisplayScreenPoint(context, point, orientation.intValue, &screenPoint, &error) else {
            throw DriverError.gestureFailed(error?.localizedDescription ?? "Touch coordinate conversion failed")
        }
        return (screenPoint, context.displayID)
    }

    static func perform(app: XCUIApplication, event: RawPointerEvent,
                        displayContext: XCDisplayContext? = nil, waitForIdle: Bool = true) throws -> NSError? {
        if waitForIdle { try Quiescence.wait(app: app, command: "raw-pointer") }
        try CommandDeadline.check()

        switch event {
        case .tap(let point):
            var error: NSError?
            let (screenPoint, display) = try touchPoint(point, app: app, displayContext: displayContext)
            try CommandDeadline.check()
            guard XCSynthesizeTapAtPoint(screenPoint, app, display, &error) else { return error }

        case .longPress(let point, let duration):
            var error: NSError?
            let (screenPoint, display) = try touchPoint(point, app: app, displayContext: displayContext)
            try CommandDeadline.check()
            guard XCSynthesizeLongPressAtPoint(screenPoint, duration, app, display, &error) else { return error }

        case .drag(let start, let end, let pressDuration, let velocity, let holdDuration):
            try Quiescence.bounded {
                start.press(
                    forDuration: pressDuration,
                    thenDragTo: end,
                    withVelocity: XCUIGestureVelocity(rawValue: CGFloat(velocity)),
                    thenHoldForDuration: holdDuration
                )
            }

        case .multiTouch(let paths, let name):
            guard !paths.isEmpty else {
                throw DriverError.invalidArgs("multiTouch requires at least one path")
            }
            let resolvedContext = try resolveDisplay(app: app, existing: displayContext)
            let convertPoint: (CGPoint) throws -> CGPoint
            let displayID: NSNumber?
            if let resolvedContext {
                displayID = resolvedContext.displayID
                convertPoint = { point in
                    let (screenPoint, _) = try touchPoint(point, app: app, displayContext: resolvedContext)
                    return screenPoint
                }
            } else {
                displayID = nil
                // On single-display devices, XCUICoordinate.screenPoint queries app.frame each call.
                // Calibrate the affine logical->screen basis once using 3 interior probe points.
                let origin = CGPoint(x: 100, y: 100)
                let delta: CGFloat = 100
                let (p0, _) = try touchPoint(origin, app: app, displayContext: nil)
                let (px, _) = try touchPoint(CGPoint(x: origin.x + delta, y: origin.y), app: app, displayContext: nil)
                let (py, _) = try touchPoint(CGPoint(x: origin.x, y: origin.y + delta), app: app, displayContext: nil)
                let ux = CGVector(dx: (px.x - p0.x) / delta, dy: (px.y - p0.y) / delta)
                let uy = CGVector(dx: (py.x - p0.x) / delta, dy: (py.y - p0.y) / delta)
                let det = abs(ux.dx * uy.dy - ux.dy * uy.dx)
                if det.isFinite && det >= 0.5 {
                    convertPoint = { point in
                        let rx = point.x - origin.x
                        let ry = point.y - origin.y
                        return CGPoint(
                            x: p0.x + rx * ux.dx + ry * uy.dx,
                            y: p0.y + rx * ux.dy + ry * uy.dy
                        )
                    }
                } else {
                    convertPoint = { point in
                        let (screenPoint, _) = try touchPoint(point, app: app, displayContext: nil)
                        return screenPoint
                    }
                }
            }

            var flatWaypoints: [XCTouchWaypoint] = []
            flatWaypoints.reserveCapacity(paths.reduce(0) { $0 + $1.waypoints.count })
            var lengths: [UInt] = []
            lengths.reserveCapacity(paths.count)
            var liftOffsets: [Double] = []
            liftOffsets.reserveCapacity(paths.count)

            for path in paths {
                guard !path.waypoints.isEmpty else {
                    throw DriverError.invalidArgs("multiTouch path cannot be empty")
                }
                lengths.append(UInt(path.waypoints.count))
                liftOffsets.append(path.liftOffset)
                for waypoint in path.waypoints {
                    let screenPoint = try convertPoint(waypoint.point)
                    flatWaypoints.append(XCTouchWaypoint(point: screenPoint, offset: waypoint.offset))
                }
            }

            try CommandDeadline.check()
            var error: NSError?
            guard XCSynthesizeMultiTouchPaths(
                flatWaypoints,
                lengths,
                liftOffsets,
                UInt(paths.count),
                name,
                app,
                displayID,
                &error
            ) else {
                return error
            }
        }
        return nil
    }
}
