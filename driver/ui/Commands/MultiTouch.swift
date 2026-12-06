import CoreGraphics
import Foundation
import XCTest
import Fory

struct MultiTouchPlan {
    let paths: [RawPointerTouchPath]
    let payload: ForyGesturePayload
    let eventName: String
}

enum MultiTouchPlanner {
    static func plan(
        args: ForyGestureArgs,
        appFrame: CGRect,
        resolvedCenter: CGPoint? = nil,
        resolvedFrom: CGPoint? = nil,
        resolvedTo: CGPoint? = nil,
        element: ForyElementSummary? = nil
    ) throws -> MultiTouchPlan {
        guard let kind = IOSUseGestureKind(rawValue: args.kind) else {
            throw DriverError.invalidArgs("gesture: unsupported kind '\(args.kind)'")
        }

        let defaultDuration = IOSUseProtocol.defaultGestureDurationSeconds(for: kind)
        let duration: Double
        if args.duration > 0 {
            guard args.duration.isFinite, args.duration <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw DriverError.invalidArgs("gesture: duration must be between 0 and \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s")
            }
            duration = args.duration
        } else {
            duration = defaultDuration
        }

        let hold: Double
        if args.hold < 0 {
            hold = IOSUseProtocol.gestureDefaultHoldSeconds
        } else {
            guard args.hold.isFinite, args.hold <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw DriverError.invalidArgs("gesture: hold must be between 0 and \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s")
            }
            hold = args.hold
        }

        let startHold: Double
        if kind == .drag {
            guard args.startHold.isFinite, args.startHold >= 0, args.startHold <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw DriverError.invalidArgs("gesture: startHold must be between 0 and \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s")
            }
            startHold = args.startHold
        } else {
            guard args.startHold == 0 else {
                throw DriverError.invalidArgs("gesture: startHold is only supported for drag")
            }
            startHold = 0
        }

        let hasBounds = appFrame.minX.isFinite && appFrame.minY.isFinite
            && appFrame.width.isFinite && appFrame.height.isFinite
            && appFrame.width > 0 && appFrame.height > 0
        let edgeInset = CGFloat(IOSUseProtocol.gestureEdgeInsetPoints)
        let safeRect: CGRect
        if hasBounds && appFrame.width > 2 * edgeInset && appFrame.height > 2 * edgeInset {
            safeRect = appFrame.insetBy(dx: edgeInset, dy: edgeInset)
        } else {
            safeRect = appFrame
        }

        let minSep = IOSUseProtocol.gestureMinimumSeparationPoints
        let dwell = IOSUseProtocol.gesturePreMoveDwellSeconds
        let moveStartOffset = dwell + startHold
        let liftOffset = moveStartOffset + duration + hold

        switch kind {
        case .pinch:
            guard args.scale.isFinite, args.scale > 0 else {
                throw DriverError.invalidArgs("gesture pinch: scale must be greater than 0")
            }
            guard abs(args.scale - 1.0) > 1e-9 else {
                throw DriverError.invalidArgs("gesture pinch: scale must not be 1")
            }
            let angleDeg = args.hasAngle ? args.angle : IOSUseProtocol.gesturePinchDefaultAngleDegrees
            guard angleDeg.isFinite else {
                throw DriverError.invalidArgs("gesture pinch: angle must be finite")
            }
            let center: CGPoint
            if let resolvedCenter {
                center = resolvedCenter
            } else if hasBounds {
                center = CGPoint(x: appFrame.midX, y: appFrame.midY)
            } else {
                throw DriverError.invalidArgs("gesture pinch: center is unavailable without app frame")
            }
            guard isFinitePoint(center) else {
                throw DriverError.invalidArgs("gesture pinch: center coordinates must be finite")
            }
            if hasBounds {
                guard containsPoint(safeRect, center) else {
                    throw DriverError.invalidArgs(
                        "gesture pinch: center (\(fmt(center.x)),\(fmt(center.y))) is outside safe screen bounds"
                    )
                }
            }

            let steps = try resolvedSteps(args.steps, kind: .pinch, duration: duration)
            let rad = angleDeg * .pi / 180.0
            let ux = cos(rad)
            let uy = sin(rad)
            let maxSpread = hasBounds
                ? 2.0 * maxHalfExtent(from: center, unitX: ux, unitY: uy, in: safeRect)
                : Double.greatestFiniteMagnitude

            let startSpread: Double
            let endSpread: Double
            if args.spread > 0 {
                guard args.spread.isFinite, args.spread >= minSep else {
                    throw DriverError.invalidArgs("gesture pinch: spread must be at least \(Int(minSep))pt")
                }
                startSpread = args.spread
                endSpread = startSpread * args.scale
                guard endSpread >= minSep - 1e-6 else {
                    throw DriverError.invalidArgs(
                        "gesture pinch: end finger spacing (\(fmt(endSpread))pt) is below minimum \(Int(minSep))pt"
                    )
                }
                if hasBounds && max(startSpread, endSpread) > maxSpread + 1e-6 {
                    throw DriverError.invalidArgs(
                        "gesture pinch: finger span (max \(fmt(max(startSpread, endSpread)))pt) exceeds safe screen bounds (\(fmt(maxSpread))pt)"
                    )
                }
            } else {
                let preferred = args.scale > 1.0
                    ? IOSUseProtocol.gesturePinchDefaultZoomInSpreadPoints
                    : IOSUseProtocol.gesturePinchDefaultZoomOutSpreadPoints
                if hasBounds {
                    guard maxSpread >= minSep - 1e-6 else {
                        throw DriverError.invalidArgs("gesture pinch: safe area around center is too small for two fingers")
                    }
                    if args.scale > 1.0 {
                        let maxStart = maxSpread / args.scale
                        startSpread = min(preferred, maxStart)
                    } else {
                        let minStart = minSep / args.scale
                        startSpread = min(maxSpread, max(preferred, minStart))
                    }
                } else {
                    startSpread = args.scale < 1.0 ? max(preferred, minSep / args.scale) : preferred
                }
                endSpread = startSpread * args.scale
                guard startSpread >= minSep - 1e-6, endSpread >= minSep - 1e-6,
                      !hasBounds || max(startSpread, endSpread) <= maxSpread + 1e-6 else {
                    throw DriverError.invalidArgs(
                        "gesture pinch: scale \(fmt(args.scale)) cannot fit within safe screen bounds (max spread \(fmt(maxSpread))pt, min \(Int(minSep))pt)"
                    )
                }
            }

            let r0 = startSpread / 2.0
            let r1 = endSpread / 2.0
            let stepCount = Int(steps)
            var paths: [RawPointerTouchPath] = []
            var startPts: [ForyPoint] = []
            var endPts: [ForyPoint] = []
            for sign in [-1.0, 1.0] {
                let startPt = CGPoint(x: center.x + CGFloat(sign * r0 * ux), y: center.y + CGFloat(sign * r0 * uy))
                let endPt = CGPoint(x: center.x + CGFloat(sign * r1 * ux), y: center.y + CGFloat(sign * r1 * uy))
                startPts.append(ForyPoint(x: Double(startPt.x), y: Double(startPt.y)))
                endPts.append(ForyPoint(x: Double(endPt.x), y: Double(endPt.y)))

                var waypoints: [RawPointerWaypoint] = []
                waypoints.reserveCapacity(stepCount + 2)
                waypoints.append(RawPointerWaypoint(point: startPt, offset: 0.0))
                waypoints.append(RawPointerWaypoint(point: startPt, offset: moveStartOffset))
                for k in 1...stepCount {
                    let t = Double(k) / Double(stepCount)
                    let r = r0 + (r1 - r0) * t
                    let pt = CGPoint(x: center.x + CGFloat(sign * r * ux), y: center.y + CGFloat(sign * r * uy))
                    waypoints.append(RawPointerWaypoint(point: pt, offset: moveStartOffset + duration * t))
                }
                paths.append(RawPointerTouchPath(waypoints: waypoints, liftOffset: liftOffset))
            }

            let payload = ForyGesturePayload(
                kind: kind.rawValue,
                fingerCount: 2,
                center: ForyPoint(x: Double(center.x), y: Double(center.y)),
                startPoints: startPts,
                endPoints: endPts,
                scale: args.scale,
                spread: startSpread,
                endSpread: endSpread,
                angle: angleDeg,
                duration: duration,
                startHold: 0,
                hold: hold,
                steps: steps,
                element: element
            )
            return MultiTouchPlan(paths: paths, payload: payload, eventName: "Pinch")

        case .pan:
            guard let from = resolvedFrom, let to = resolvedTo, isFinitePoint(from), isFinitePoint(to) else {
                throw DriverError.invalidArgs("gesture pan: valid --from and --to points are required")
            }
            let dx = Double(to.x - from.x)
            let dy = Double(to.y - from.y)
            let dist = hypot(dx, dy)
            guard dist > 0.5 else {
                throw DriverError.invalidArgs("gesture pan: --from and --to must be distinct points")
            }
            if hasBounds {
                guard containsPoint(safeRect, from), containsPoint(safeRect, to) else {
                    throw DriverError.invalidArgs("gesture pan: --from and --to must lie inside safe screen bounds")
                }
            }

            let nx = -dy / dist
            let ny = dx / dist
            let maxSpread = hasBounds
                ? 2.0 * min(
                    maxHalfExtent(from: from, unitX: nx, unitY: ny, in: safeRect),
                    maxHalfExtent(from: to, unitX: nx, unitY: ny, in: safeRect)
                )
                : Double.greatestFiniteMagnitude

            let spread: Double
            if args.spread > 0 {
                guard args.spread.isFinite, args.spread >= minSep else {
                    throw DriverError.invalidArgs("gesture pan: spread must be at least \(Int(minSep))pt")
                }
                if hasBounds && args.spread > maxSpread + 1e-6 {
                    throw DriverError.invalidArgs(
                        "gesture pan: spread \(fmt(args.spread))pt exceeds safe screen bounds (max \(fmt(maxSpread))pt)"
                    )
                }
                spread = args.spread
            } else {
                spread = hasBounds ? min(IOSUseProtocol.gesturePanDefaultSpreadPoints, maxSpread) : IOSUseProtocol.gesturePanDefaultSpreadPoints
                guard spread >= minSep - 1e-6 else {
                    throw DriverError.invalidArgs("gesture pan: safe area orthogonal to pan path is too small for two fingers")
                }
            }

            let steps = try resolvedSteps(args.steps, kind: .pan, duration: duration)
            let stepCount = Int(steps)
            let half = spread / 2.0
            var paths: [RawPointerTouchPath] = []
            var startPts: [ForyPoint] = []
            var endPts: [ForyPoint] = []
            for sign in [-1.0, 1.0] {
                let startPt = CGPoint(x: from.x + CGFloat(sign * half * nx), y: from.y + CGFloat(sign * half * ny))
                let endPt = CGPoint(x: to.x + CGFloat(sign * half * nx), y: to.y + CGFloat(sign * half * ny))
                startPts.append(ForyPoint(x: Double(startPt.x), y: Double(startPt.y)))
                endPts.append(ForyPoint(x: Double(endPt.x), y: Double(endPt.y)))

                var waypoints: [RawPointerWaypoint] = []
                waypoints.reserveCapacity(stepCount + 2)
                waypoints.append(RawPointerWaypoint(point: startPt, offset: 0.0))
                waypoints.append(RawPointerWaypoint(point: startPt, offset: moveStartOffset))
                for k in 1...stepCount {
                    let t = Double(k) / Double(stepCount)
                    let pt = CGPoint(
                        x: startPt.x + (endPt.x - startPt.x) * CGFloat(t),
                        y: startPt.y + (endPt.y - startPt.y) * CGFloat(t)
                    )
                    waypoints.append(RawPointerWaypoint(point: pt, offset: moveStartOffset + duration * t))
                }
                paths.append(RawPointerTouchPath(waypoints: waypoints, liftOffset: liftOffset))
            }

            let payload = ForyGesturePayload(
                kind: kind.rawValue,
                fingerCount: 2,
                fromPoint: ForyPoint(x: Double(from.x), y: Double(from.y)),
                toPoint: ForyPoint(x: Double(to.x), y: Double(to.y)),
                startPoints: startPts,
                endPoints: endPts,
                spread: spread,
                endSpread: spread,
                duration: duration,
                startHold: 0,
                hold: hold,
                steps: steps
            )
            return MultiTouchPlan(paths: paths, payload: payload, eventName: "Two-Finger Pan")

        case .rotate:
            guard args.angle.isFinite, abs(args.angle) > 1e-9 else {
                throw DriverError.invalidArgs("gesture rotate: angle must be finite and non-zero")
            }
            let center: CGPoint
            if let resolvedCenter {
                center = resolvedCenter
            } else if hasBounds {
                center = CGPoint(x: appFrame.midX, y: appFrame.midY)
            } else {
                throw DriverError.invalidArgs("gesture rotate: center is unavailable without app frame")
            }
            guard isFinitePoint(center) else {
                throw DriverError.invalidArgs("gesture rotate: center coordinates must be finite")
            }
            if hasBounds {
                guard containsPoint(safeRect, center) else {
                    throw DriverError.invalidArgs(
                        "gesture rotate: center (\(fmt(center.x)),\(fmt(center.y))) is outside safe screen bounds"
                    )
                }
            }

            let steps = try resolvedSteps(args.steps, kind: .rotate, duration: duration, angleDegrees: args.angle)
            let stepCount = Int(steps)
            let deltaRad = args.angle * .pi / 180.0
            let theta0 = 0.0
            let minRadius = minSep / 2.0

            var maxRadius = Double.greatestFiniteMagnitude
            if hasBounds {
                for k in 0...stepCount {
                    let t = Double(k) / Double(stepCount)
                    let theta = theta0 + deltaRad * t
                    let extent = maxHalfExtent(from: center, unitX: cos(theta), unitY: sin(theta), in: safeRect)
                    maxRadius = min(maxRadius, extent)
                }
            }

            let radius: Double
            if args.radius > 0 {
                guard args.radius.isFinite, args.radius >= minRadius else {
                    throw DriverError.invalidArgs("gesture rotate: radius must be at least \(Int(minRadius))pt")
                }
                if hasBounds && args.radius > maxRadius + 1e-6 {
                    throw DriverError.invalidArgs(
                        "gesture rotate: radius \(fmt(args.radius))pt exceeds safe screen bounds (max \(fmt(maxRadius))pt)"
                    )
                }
                radius = args.radius
            } else {
                radius = hasBounds ? min(IOSUseProtocol.gestureRotateDefaultRadiusPoints, maxRadius) : IOSUseProtocol.gestureRotateDefaultRadiusPoints
                guard radius >= minRadius - 1e-6 else {
                    throw DriverError.invalidArgs("gesture rotate: safe area around center is too small for two fingers")
                }
            }

            var paths: [RawPointerTouchPath] = []
            var startPts: [ForyPoint] = []
            var endPts: [ForyPoint] = []
            for sign in [1.0, -1.0] {
                let startPt = CGPoint(
                    x: center.x + CGFloat(sign * radius * cos(theta0)),
                    y: center.y + CGFloat(sign * radius * sin(theta0))
                )
                let endTheta = theta0 + deltaRad
                let endPt = CGPoint(
                    x: center.x + CGFloat(sign * radius * cos(endTheta)),
                    y: center.y + CGFloat(sign * radius * sin(endTheta))
                )
                startPts.append(ForyPoint(x: Double(startPt.x), y: Double(startPt.y)))
                endPts.append(ForyPoint(x: Double(endPt.x), y: Double(endPt.y)))

                var waypoints: [RawPointerWaypoint] = []
                waypoints.reserveCapacity(stepCount + 2)
                waypoints.append(RawPointerWaypoint(point: startPt, offset: 0.0))
                waypoints.append(RawPointerWaypoint(point: startPt, offset: moveStartOffset))
                for k in 1...stepCount {
                    let t = Double(k) / Double(stepCount)
                    let theta = theta0 + deltaRad * t
                    let pt = CGPoint(
                        x: center.x + CGFloat(sign * radius * cos(theta)),
                        y: center.y + CGFloat(sign * radius * sin(theta))
                    )
                    waypoints.append(RawPointerWaypoint(point: pt, offset: moveStartOffset + duration * t))
                }
                paths.append(RawPointerTouchPath(waypoints: waypoints, liftOffset: liftOffset))
            }

            let payload = ForyGesturePayload(
                kind: kind.rawValue,
                fingerCount: 2,
                center: ForyPoint(x: Double(center.x), y: Double(center.y)),
                startPoints: startPts,
                endPoints: endPts,
                spread: radius * 2.0,
                endSpread: radius * 2.0,
                angle: args.angle,
                radius: radius,
                duration: duration,
                startHold: 0,
                hold: hold,
                steps: steps,
                element: element
            )
            return MultiTouchPlan(paths: paths, payload: payload, eventName: "Rotate")

        case .drag:
            guard let from = resolvedFrom, let to = resolvedTo, isFinitePoint(from), isFinitePoint(to) else {
                throw DriverError.invalidArgs("gesture drag: valid --from and --to points are required")
            }
            guard hypot(Double(to.x - from.x), Double(to.y - from.y)) > 0.5 else {
                throw DriverError.invalidArgs("gesture drag: --from and --to must be distinct points")
            }
            if hasBounds {
                guard containsPoint(appFrame, from), containsPoint(appFrame, to) else {
                    throw DriverError.invalidArgs("gesture drag: --from and --to must lie inside app bounds")
                }
            }

            let steps = try resolvedSteps(args.steps, kind: .drag, duration: duration)
            let stepCount = Int(steps)
            var waypoints: [RawPointerWaypoint] = []
            waypoints.reserveCapacity(stepCount + 2)
            waypoints.append(RawPointerWaypoint(point: from, offset: 0.0))
            waypoints.append(RawPointerWaypoint(point: from, offset: moveStartOffset))
            for k in 1...stepCount {
                let t = Double(k) / Double(stepCount)
                let pt = CGPoint(
                    x: from.x + (to.x - from.x) * CGFloat(t),
                    y: from.y + (to.y - from.y) * CGFloat(t)
                )
                waypoints.append(RawPointerWaypoint(point: pt, offset: moveStartOffset + duration * t))
            }
            let path = RawPointerTouchPath(waypoints: waypoints, liftOffset: liftOffset)
            let payload = ForyGesturePayload(
                kind: kind.rawValue,
                fingerCount: 1,
                fromPoint: ForyPoint(x: Double(from.x), y: Double(from.y)),
                toPoint: ForyPoint(x: Double(to.x), y: Double(to.y)),
                startPoints: [ForyPoint(x: Double(from.x), y: Double(from.y))],
                endPoints: [ForyPoint(x: Double(to.x), y: Double(to.y))],
                duration: duration,
                startHold: startHold,
                hold: hold,
                steps: steps
            )
            return MultiTouchPlan(paths: [path], payload: payload, eventName: "Drag")
        }
    }

    private static func resolvedSteps(
        _ requested: Int32,
        kind: IOSUseGestureKind,
        duration: Double,
        angleDegrees: Double = 0
    ) throws -> Int32 {
        if requested > 0 {
            guard requested <= IOSUseProtocol.gestureMaximumSteps else {
                throw DriverError.invalidArgs("gesture: steps must not exceed \(IOSUseProtocol.gestureMaximumSteps)")
            }
            return requested
        }
        return IOSUseProtocol.defaultGestureSteps(kind: kind, durationSeconds: duration, angleDegrees: angleDegrees)
    }

    private static func maxHalfExtent(from center: CGPoint, unitX: Double, unitY: Double, in rect: CGRect) -> Double {
        let marginX = min(Double(center.x - rect.minX), Double(rect.maxX - center.x))
        let marginY = min(Double(center.y - rect.minY), Double(rect.maxY - center.y))
        guard marginX >= -1e-6, marginY >= -1e-6 else { return 0 }
        let clampedX = max(0, marginX)
        let clampedY = max(0, marginY)
        let limitX = abs(unitX) > 1e-9 ? clampedX / abs(unitX) : Double.greatestFiniteMagnitude
        let limitY = abs(unitY) > 1e-9 ? clampedY / abs(unitY) : Double.greatestFiniteMagnitude
        return min(limitX, limitY)
    }

    private static func containsPoint(_ rect: CGRect, _ point: CGPoint) -> Bool {
        point.x >= rect.minX - 1e-6
            && point.x <= rect.maxX + 1e-6
            && point.y >= rect.minY - 1e-6
            && point.y <= rect.maxY + 1e-6
    }

    private static func isFinitePoint(_ point: CGPoint) -> Bool {
        point.x.isFinite && point.y.isFinite
    }

    private static func fmt(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private static func fmt(_ value: CGFloat) -> String {
        String(format: "%.1f", Double(value))
    }
}

enum MultiTouchCommands {
    static func gesture(_ args: ForyGestureArgs) throws -> ForyResponseFrame {
        guard let kind = IOSUseGestureKind(rawValue: args.kind) else {
            return try Codec.foryError(
                "gesture: unsupported kind '\(args.kind)'",
                category: IOSUseErrorCategory.validation,
                code: IOSUseErrorCode.invalidArguments,
                phase: IOSUseErrorPhase.validation
            )
        }
        let app = try Session.shared.ensureActive()

        switch kind {
        case .pinch, .rotate:
            let centerTarget = args.center
            if let pt = centerTarget.point {
                guard centerTarget.traits.isEmpty, centerTarget.cindex == nil else {
                    return try Codec.foryError(
                        "gesture \(kind.rawValue): traits/cindex require a label center target",
                        category: IOSUseErrorCategory.validation,
                        code: IOSUseErrorCode.invalidArguments,
                        phase: IOSUseErrorPhase.validation,
                        target: centerTarget
                    )
                }
                try Quiescence.wait(app: app, command: "gesture.\(kind.rawValue)")
                let (appFrame, displayContext, snapshot) = resolveFrameForPointGesture(app: app)
                defer { withExtendedLifetime(snapshot) {} }
                let plan = try MultiTouchPlanner.plan(
                    args: args,
                    appFrame: appFrame,
                    resolvedCenter: CGPoint(x: pt.x, y: pt.y)
                )
                return try perform(plan, app: app, displayContext: displayContext)
            }

            if !centerTarget.label.isEmpty {
                try Quiescence.wait(app: app, command: "gesture.\(kind.rawValue)")
                switch try resolveSemanticTouchTarget(centerTarget, command: "gesture \(kind.rawValue)") {
                case .found(let snapshot, let elem, let frame):
                    defer { withExtendedLifetime(snapshot) {} }
                    let plan = try MultiTouchPlanner.plan(
                        args: args,
                        appFrame: snapshot.appFrame,
                        resolvedCenter: CGPoint(x: frame.midX, y: frame.midY),
                        element: makeForyElementSummary(elem.node)
                    )
                    return try perform(plan, app: app, displayContext: snapshot.root.displayContext)
                case .failure(let response):
                    return response
                }
            }

            guard centerTarget.traits.isEmpty, centerTarget.cindex == nil else {
                return try Codec.foryError(
                    "gesture \(kind.rawValue): traits/cindex require a label center target",
                    category: IOSUseErrorCategory.validation,
                    code: IOSUseErrorCode.invalidArguments,
                    phase: IOSUseErrorPhase.validation,
                    target: centerTarget
                )
            }

            // Omitted center defaults to the current appFrame center.
            try Quiescence.wait(app: app, command: "gesture.\(kind.rawValue)")
            guard let cs = captureCleanedSnapshot() else {
                return try Codec.foryError(
                    "gesture \(kind.rawValue): failed to take snapshot to determine viewport center",
                    category: IOSUseErrorCategory.lookup,
                    code: IOSUseErrorCode.snapshotFailed,
                    phase: IOSUseErrorPhase.snapshot,
                    retryable: true
                )
            }
            defer { withExtendedLifetime(cs) {} }
            let plan = try MultiTouchPlanner.plan(args: args, appFrame: cs.appFrame)
            return try perform(plan, app: app, displayContext: cs.root.displayContext)

        case .pan, .drag:
            let fromTarget = args.fromTarget
            let toTarget = args.toTarget
            if let fromPt = fromTarget.point, let toPt = toTarget.point {
                try Quiescence.wait(app: app, command: "gesture.\(kind.rawValue)")
                let (appFrame, displayContext, snapshot) = resolveFrameForPointGesture(app: app)
                defer { withExtendedLifetime(snapshot) {} }
                let plan = try MultiTouchPlanner.plan(
                    args: args,
                    appFrame: appFrame,
                    resolvedFrom: CGPoint(x: fromPt.x, y: fromPt.y),
                    resolvedTo: CGPoint(x: toPt.x, y: toPt.y)
                )
                return try perform(plan, app: app, displayContext: displayContext)
            }

            try Quiescence.wait(app: app, command: "gesture.\(kind.rawValue)")
            guard let cs = captureCleanedSnapshot() else {
                return try Codec.foryError(
                    "gesture \(kind.rawValue): failed to take snapshot",
                    category: IOSUseErrorCategory.lookup,
                    code: IOSUseErrorCode.snapshotFailed,
                    phase: IOSUseErrorPhase.snapshot,
                    retryable: true
                )
            }
            defer { withExtendedLifetime(cs) {} }
            let fromPoint: CGPoint
            switch try resolveEndpoint(fromTarget, cs: cs) {
            case .point(let point): fromPoint = point
            case .failure(let response): return response
            }
            let toPoint: CGPoint
            switch try resolveEndpoint(toTarget, cs: cs) {
            case .point(let point): toPoint = point
            case .failure(let response): return response
            }
            let plan = try MultiTouchPlanner.plan(
                args: args,
                appFrame: cs.appFrame,
                resolvedFrom: fromPoint,
                resolvedTo: toPoint
            )
            return try perform(plan, app: app, displayContext: cs.root.displayContext)
        }
    }

    private enum EndpointResolution {
        case point(CGPoint)
        case failure(ForyResponseFrame)
    }

    private static func resolveEndpoint(_ target: ForyTarget, cs: CleanedSnapshot) throws -> EndpointResolution {
        if let pt = target.point {
            return .point(CGPoint(x: pt.x, y: pt.y))
        }
        guard !target.label.isEmpty else {
            return .failure(try Codec.foryError(
                "gesture: target requires coordinates or a label",
                category: IOSUseErrorCategory.validation,
                code: IOSUseErrorCode.invalidArguments,
                phase: IOSUseErrorPhase.validation,
                target: target
            ))
        }
        switch rawFindInSnapshot(target, cs: cs, visibility: .only) {
        case .found(let element):
            guard let frame = interactionFrame(element.node) else {
                return .failure(try notFoundResponse(target, suggestions: []))
            }
            return .point(CGPoint(x: frame.midX, y: frame.midY))
        case .ambiguous(let matches):
            return .failure(try ambiguityResponse(target, matches: matches))
        case .fuzzy(let suggestions):
            return .failure(try notFoundResponse(target, suggestions: suggestions))
        case .notFound(let suggestions, let rejected):
            return .failure(try notFoundResponse(target, suggestions: suggestions, rejected: rejected))
        }
    }

    private static func resolveFrameForPointGesture(
        app: XCUIApplication
    ) -> (CGRect, XCDisplayContext?, CleanedSnapshot?) {
        if XCHasMultipleDisplays() {
            var error: NSError?
            if let context = XCResolveDisplayContext(app, nil, &error) {
                return (context.windowFrame, context, nil)
            }
        }
        let directFrame = app.frame
        if directFrame.width > 0 && directFrame.height > 0 && directFrame.width.isFinite && directFrame.height.isFinite {
            return (directFrame, nil, nil)
        }
        if let cs = captureCleanedSnapshot() {
            return (cs.appFrame, cs.root.displayContext, cs)
        }
        return (.zero, nil, nil)
    }

    private static func perform(
        _ plan: MultiTouchPlan,
        app: XCUIApplication,
        displayContext: XCDisplayContext?
    ) throws -> ForyResponseFrame {
        if let error = try RawPointer.perform(
            app: app,
            event: .multiTouch(paths: plan.paths, name: plan.eventName),
            displayContext: displayContext,
            waitForIdle: false
        ) {
            throw DriverError.gestureFailed("\(plan.eventName.lowercased()) synthesis failed: \(error.localizedDescription)")
        }
        return try Codec.foryOK(plan.payload)
    }
}
