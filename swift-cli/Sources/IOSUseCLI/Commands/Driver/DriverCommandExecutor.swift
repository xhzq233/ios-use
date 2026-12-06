import Foundation
import CoreFoundation
import IOSUseProtocol

enum DriverCommandPayload {
    case dom(ForyDomPayload)
    case waitFor(ForyWaitForPayload)
    case screenshot(Data)
    case screenshotCapture(ScreenshotCapture)
    case element(ForyElementPayload)
    case swipe(ForySwipePayload)
    case gesture(ForyGesturePayload)
    case alert(ForyAlertPayload)
    case rotate(ForyRotatePayload)
}

struct DriverCommandResult {
    var stdout: String
    var payload: DriverCommandPayload?
    var postDom: ForyDomPayload? = nil
    var observation: DomObservation.Output? = nil
    var artifact: ScreenshotArtifactService.Result? = nil
}

enum DriverCommandExecutionError: Error, CustomStringConvertible {
    case postconditionFailed(label: String, underlying: Error)

    var description: String {
        switch self {
        case .postconditionFailed(let label, let underlying):
            return "\(label) failed after mutation: \(underlying)"
        }
    }
}

enum DriverCommandExecutor {
    typealias ClientRunner = ((DriverCommandClient) throws -> DriverCommandPayload?) throws -> DriverCommandPayload?

    static func execute(action: DriverAction, paths: IOSUsePaths, hostDeviceTypeHint: String? = nil, detailedDom: Bool = false, clientRunner: ClientRunner) throws -> DriverCommandResult {
        let observer = action.observesDom ? try DomObservation(paths: paths, detailed: detailedDom) : nil
        let startedAt = CFAbsoluteTimeGetCurrent()
        var ok = false
        defer {
            appendActionLog(
                action: action.name,
                ok: ok,
                elapsedMs: Int((CFAbsoluteTimeGetCurrent() - startedAt) * IOSUseProtocol.millisecondsPerSecond),
                paths: paths
            )
        }
        switch action {
        case .dom(let raw, let waitQuiescence, let diff):
            let payload = try requiredPayload(clientRunner { .dom(try $0.observeDOM(observer!.arguments(raw: raw, waitQuiescence: waitQuiescence, diff: diff))) }, as: ForyDomPayload.self)
            let observation = try observer!.observe(payload, diff: diff)
            ok = true
            return DriverCommandResult(stdout: observation.text, payload: .dom(payload), observation: observation)

        case .waitFor(let label, let timeout, let traits, let cindex, let gone, let matchMode):
            let payload = try requiredPayload(clientRunner {
                .waitFor(try $0.waitFor(
                    label: label,
                    timeout: timeout,
                    traits: traits,
                    cindex: cindex,
                    gone: gone,
                    matchMode: matchMode
                ))
            }, as: ForyWaitForPayload.self)
            ok = true
            return DriverCommandResult(stdout: DriverOutput.formatWaitFor(label: label, payload: payload, gone: gone), payload: .waitFor(payload))

        case .screenshot(let name, let ocr):
            let capture = try ScreenshotCaptureCoordinator.capture(paths: paths) {
                try requiredPayload(
                    clientRunner { .screenshotCapture(try $0.screenshotCapture()) },
                    as: ScreenshotCapture.self
                )
            }
            let artifactWork = try ScreenshotArtifactService.start(
                capture: capture,
                paths: paths,
                name: name,
                defaultName: "screenshot",
                ocr: ocr
            )
            let artifact = try artifactWork.finish()
            ok = true
            return DriverCommandResult(
                stdout: artifact.stdout,
                payload: .screenshot(capture.jpeg),
                artifact: artifact
            )

        case .tap(let target, let offset, let offsetRatio, let traits, let cindex, let postDom):
            let params = try resolveTapParams(target, offset: offset, offsetRatio: offsetRatio, traits: traits, cindex: cindex)
            let payload = try requiredPayload(clientRunner {
                .element(try $0.tap(target: params.target, traits: traits, cindex: cindex, offset: params.offset, ratio: params.ratio))
            }, as: ForyElementPayload.self)
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(stdout: "Tap\n\(DriverOutput.formatElement(payload))", payload: .element(payload)),
                postDom: postDom,
                observer: observer,
                clientRunner: clientRunner
            )
            ok = true
            return result

        case .longPress(let target, let duration, let traits, let cindex, let postDom):
            let foryTarget = try resolveTarget(target, traits: traits, cindex: cindex)
            let payload = try requiredPayload(clientRunner {
                .element(try $0.longPress(target: foryTarget, durationMs: duration, traits: traits, cindex: cindex))
            }, as: ForyElementPayload.self)
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(stdout: "Longpress\n\(DriverOutput.formatElement(payload))", payload: .element(payload)),
                postDom: postDom,
                observer: observer,
                clientRunner: clientRunner
            )
            ok = true
            return result

        case .input(let tap, let content, let delete, let enter, let traits, let cindex, let postDom, let replace):
            let tapTarget = try resolveInputTapTarget(tap, traits: traits, cindex: cindex)
            let payload = try requiredPayload(
                clientRunner {
                    if replace {
                        return .element(try $0.replaceText(
                            tap: tapTarget,
                            content: content,
                            enter: enter,
                            traits: traits,
                            cindex: cindex
                        ))
                    }
                    return .element(
                        try $0.input(
                            tap: tapTarget,
                            content: content,
                            deleteCount: delete,
                            enter: enter,
                            traits: traits,
                            cindex: cindex
                        )
                    )
                },
                as: ForyElementPayload.self
            )
            let targetDescription = tap.map { " after tapping \"\($0)\"" } ?? ""
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(
                    stdout: "Input \"\(content)\"\(targetDescription)"
                        + " delete=\(delete) enter=\(enter) replace=\(replace)\n",
                    payload: .element(payload)
                ),
                postDom: postDom,
                observer: observer,
                clientRunner: clientRunner
            )
            ok = true
            return result

        case .swipe(let to, let from, let find, let dir, let distance, let traits, let cindex, let postDom):
            let params = try resolveSwipeParams(to: to, from: from, find: find, traits: traits, cindex: cindex)
            let payload = try requiredPayload(clientRunner {
                .swipe(try $0.swipe(to: params.to, from: params.from, find: params.find, distance: distance, dir: dir, traits: traits, cindex: cindex))
            }, as: ForySwipePayload.self)
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(stdout: DriverOutput.formatSwipe(payload), payload: .swipe(payload)),
                postDom: postDom,
                observer: observer,
                clientRunner: clientRunner
            )
            ok = true
            return result

        case .gesture(let options):
            let args = try resolveGestureArgs(options)
            let payload = try requiredPayload(clientRunner {
                .gesture(try $0.gesture(args: args))
            }, as: ForyGesturePayload.self)
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(stdout: DriverOutput.formatGesture(payload), payload: .gesture(payload)),
                postDom: options.postDom,
                observer: observer,
                clientRunner: clientRunner
            )
            ok = true
            return result

        case .activateApp(let bundleId):
            _ = try clientRunner {
                try $0.activateApp(bundleId: bundleId)
                return nil
            }
            ok = true
            return DriverCommandResult(stdout: "App \(bundleId) activated\n", payload: nil)

        case .terminateApp(let bundleId):
            do {
                _ = try clientRunner {
                    try $0.terminateApp(bundleId: bundleId)
                    return nil
                }
            } catch {
                if IOSUseCLI.isAppNotRunningError(error) {
                    ok = true
                    return DriverCommandResult(stdout: "App \(bundleId) not running, skipped terminate\n", payload: nil)
                }
                throw error
            }
            ok = true
            return DriverCommandResult(stdout: "App \(bundleId) terminated\n", payload: nil)

        case .home(let postDom):
            _ = try clientRunner {
                try $0.home()
                return nil
            }
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(stdout: "Pressed Home\n", payload: nil),
                postDom: postDom, observer: observer, clientRunner: clientRunner)
            ok = true
            return result

        case .rotate(let orientation, let postDom):
            let payload = try requiredPayload(
                clientRunner { .rotate(try $0.rotate(orientation: orientation)) },
                as: ForyRotatePayload.self
            )
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(
                    stdout: "Rotated to \(payload.requestedOrientation) (actual: \(payload.actualOrientation))\n",
                    payload: .rotate(payload)
                ),
                postDom: postDom,
                observer: observer,
                clientRunner: clientRunner
            )
            ok = true
            return result

        case .dismissAlert(let options):
            let args = dismissAlertArgs(options)
            let payload = try requiredPayload(
                clientRunner { .alert(try $0.dismissAlert(args: args)) },
                as: ForyAlertPayload.self
            )
            let result = try appendPostDomIfNeeded(
                DriverCommandResult(stdout: DriverOutput.formatAlert(payload), payload: .alert(payload)),
                postDom: options.postDom, observer: observer, clientRunner: clientRunner)
            ok = true
            return result
        }
    }

    static func validate(action: DriverAction) throws {
        switch action {
        case .tap(let target, let offset, let offsetRatio, let traits, let cindex, _):
            _ = try resolveTapParams(target, offset: offset, offsetRatio: offsetRatio, traits: traits, cindex: cindex)
        case .longPress(let target, _, let traits, let cindex, _):
            _ = try resolveTarget(target, traits: traits, cindex: cindex)
        case .input(let tap, _, _, _, let traits, let cindex, _, _):
            _ = try resolveInputTapTarget(tap, traits: traits, cindex: cindex)
        case .swipe(let to, let from, let find, _, _, let traits, let cindex, _):
            _ = try resolveSwipeParams(to: to, from: from, find: find, traits: traits, cindex: cindex)
        case .gesture(let options):
            _ = try resolveGestureArgs(options)
        default:
            break
        }
    }

    static func dismissAlertArgs(_ options: DismissAlertOptions) -> ForyDismissAlertArgs {
        let selection: IOSUseAlertSelectionMode
        let index: Int32
        let label: String
        switch options.selection {
        case .onlyButton:
            selection = .onlyButton
            index = -1
            label = ""
        case .index(let value):
            selection = .index
            index = Int32(clamping: value)
            label = ""
        case .label(let value):
            selection = .label
            index = -1
            label = value
        case .visualPrimary:
            selection = .visualPrimary
            index = -1
            label = ""
        }
        let scope: IOSUseAlertScope
        switch options.scope {
        case .any: scope = .any
        case .springboard: scope = .springboard
        case .app: scope = .activeApp
        }
        return ForyDismissAlertArgs(
            selection: selection.rawValue,
            index: index,
            label: label,
            scope: scope.rawValue,
            wait: options.wait
        )
    }

    private static func appendPostDomIfNeeded(_ result: DriverCommandResult, postDom: PostDomMode?, observer: DomObservation?, clientRunner: ClientRunner) throws -> DriverCommandResult {
        guard let postDom else { return result }
        let title = postDom.milliseconds.map { "DOM after \($0)ms" } ?? "DOM after quiescence"
        do {
            let payload = try collectPostDom(mode: postDom, observer: observer, clientRunner: clientRunner)
            let observation = try observer!.observe(payload, diff: postDom.diff)
            var result = result
            if !result.stdout.hasSuffix("\n") { result.stdout += "\n" }
            result.stdout += "\n\(title)\n" + observation.text
            result.postDom = payload
            result.observation = observation
            return result
        } catch {
            throw DriverCommandExecutionError.postconditionFailed(label: title, underlying: error)
        }
    }

    static func collectPostDom(mode: PostDomMode, observer: DomObservation? = nil, clientRunner: ClientRunner) throws -> ForyDomPayload {
        if let milliseconds = mode.milliseconds {
            Thread.sleep(forTimeInterval: Double(milliseconds) / 1000)
        }
        return try postMutationDom(args: observer?.arguments(waitQuiescence: mode.milliseconds == nil, diff: mode.diff) ?? ForyDomArgs(waitQuiescence: mode.milliseconds == nil), clientRunner: clientRunner)
    }

    static func collectPostDom(mode: PostDomMode, paths: IOSUsePaths, detailed: Bool = false) throws -> ForyDomPayload {
        try collectPostDom(mode: mode, observer: DomObservation(paths: paths, detailed: detailed)) { body in
            try DriverCommandExecution.withLockedClient(paths: paths, body)
        }
    }

    private static func postMutationDom(
        args: ForyDomArgs,
        clientRunner: ClientRunner
    ) throws -> ForyDomPayload {
        let deadline = CFAbsoluteTimeGetCurrent() + IOSUseProtocol.postMutationSnapshotRetrySeconds
        while true {
            do {
                return try requiredPayload(
                    clientRunner {
                        .dom(try $0.observeDOM(args))
                    },
                    as: ForyDomPayload.self
                )
            } catch DriverClientError.driverError(_, let payload)
                where payload.code == IOSUseErrorCode.snapshotFailed
                    && payload.retryable
                    && !payload.fatal
                    && CFAbsoluteTimeGetCurrent() < deadline {
                Thread.sleep(forTimeInterval: IOSUseProtocol.postMutationSnapshotRetryPollSeconds)
            }
        }
    }

    private static func appendActionLog(action: String, ok: Bool, elapsedMs: Int, paths: IOSUsePaths) {
        CLILogService.append(paths: paths, [
            "[cli-action] action=\(action) ok=\(ok) elapsed=\(elapsedMs)ms"
        ])
    }

    static func resolveTapParams(
        _ target: String,
        offset: String?,
        offsetRatio: String?,
        traits: String?,
        cindex: Int32?
    ) throws -> (target: ForyTarget, offset: ForyPoint?, ratio: ForyPoint?) {
        let foryTarget = try resolveTarget(target, traits: traits, cindex: cindex)
        if foryTarget.point != nil && (offset != nil || offsetRatio != nil) {
            throw CLIParseError.invalidValue("offset requires element label, not absolute point")
        }
        let offsetPoint = try offset.map { try pointPair($0, emptyDefault: 0) }
        let ratioPoint = try offsetPoint == nil
            ? offsetRatio.map {
                try pointPair(
                    $0,
                    emptyDefault: IOSUseProtocol.defaultTargetRatio
                )
            }
            : nil
        return (foryTarget, offsetPoint, ratioPoint)
    }

    static func resolveSwipeParams(to: String?, from: String?, find: String?, traits: String?, cindex: Int32?) throws -> (to: ForyTarget, from: ForyTarget, find: ForyTarget) {
        guard to == nil || find == nil else {
            throw CLIParseError.invalidValue("Use only one of --to or --find")
        }
        if to != nil || find != nil {
            guard let from, !from.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CLIParseError.invalidValue("--to and --find require --from <label|x,y>")
            }
        }
        let toTarget = try resolveTarget(to, traits: find == nil ? traits : nil, cindex: find == nil ? cindex : nil)
        let findTarget = try resolveTarget(find, traits: find != nil ? traits : nil, cindex: find != nil ? cindex : nil)
        if find != nil && (findTarget.point != nil || findTarget.label.isEmpty) {
            throw CLIParseError.invalidValue("--find requires a label")
        }
        if to != nil && toTarget.point == nil && toTarget.label.isEmpty {
            throw CLIParseError.invalidValue("--to requires a label or x,y")
        }
        return (toTarget, try resolveTarget(from), findTarget)
    }

    static func resolveGestureArgs(_ options: GestureOptions) throws -> ForyGestureArgs {
        if let duration = options.duration {
            guard duration.isFinite, duration > 0 else {
                throw CLIParseError.invalidValue("--duration must be greater than 0")
            }
            guard duration <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw CLIParseError.invalidValue(
                    "--duration must be at most \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s"
                )
            }
        }
        if let hold = options.hold {
            guard hold.isFinite, hold >= 0 else {
                throw CLIParseError.invalidValue("--hold must be non-negative")
            }
            guard hold <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw CLIParseError.invalidValue(
                    "--hold must be at most \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s"
                )
            }
        }
        if let startHold = options.startHold {
            guard options.kind == .drag else {
                throw CLIParseError.invalidValue("--start-hold is only supported for gesture drag")
            }
            guard startHold.isFinite, startHold >= 0 else {
                throw CLIParseError.invalidValue("--start-hold must be non-negative")
            }
            guard startHold <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw CLIParseError.invalidValue(
                    "--start-hold must be at most \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s"
                )
            }
        }
        if let steps = options.steps {
            guard steps > 0, steps <= IOSUseProtocol.gestureMaximumSteps else {
                throw CLIParseError.invalidValue(
                    "--steps must be between 1 and \(IOSUseProtocol.gestureMaximumSteps)"
                )
            }
        }

        let minSep = IOSUseProtocol.gestureMinimumSeparationPoints
        var centerTarget = ForyTarget()
        var fromTarget = ForyTarget()
        var toTarget = ForyTarget()

        switch options.kind {
        case .pinch:
            guard let scale = options.scale else {
                throw CLIParseError.missingRequiredOption("--scale")
            }
            guard scale.isFinite, scale > 0 else {
                throw CLIParseError.invalidValue("--scale must be greater than 0")
            }
            guard abs(scale - 1.0) > 1e-9 else {
                throw CLIParseError.invalidValue("--scale must not be 1")
            }
            if let spread = options.spread {
                guard spread.isFinite, spread >= minSep else {
                    throw CLIParseError.invalidValue(
                        "--spread must be at least \(Int(minSep))pt"
                    )
                }
                guard spread * scale >= minSep else {
                    throw CLIParseError.invalidValue(
                        "end finger spacing (spread * scale) must be at least \(Int(minSep))pt"
                    )
                }
            }
            if let angle = options.angle, !angle.isFinite {
                throw CLIParseError.invalidValue("--angle must be a finite number")
            }
            centerTarget = try resolveTarget(options.center, traits: options.traits, cindex: options.cindex)

        case .pan:
            guard let from = options.from, !from.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CLIParseError.missingRequiredOption("--from")
            }
            guard let to = options.to, !to.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CLIParseError.missingRequiredOption("--to")
            }
            if let spread = options.spread {
                guard spread.isFinite, spread >= minSep else {
                    throw CLIParseError.invalidValue(
                        "--spread must be at least \(Int(minSep))pt"
                    )
                }
            }
            fromTarget = try resolveTarget(from)
            toTarget = try resolveTarget(to)
            if let p0 = fromTarget.point, let p1 = toTarget.point {
                guard hypot(p1.x - p0.x, p1.y - p0.y) > 0.5 else {
                    throw CLIParseError.invalidValue("--from and --to must be distinct points")
                }
            }

        case .rotate:
            guard let angle = options.angle else {
                throw CLIParseError.missingRequiredOption("--angle")
            }
            guard angle.isFinite, abs(angle) > 1e-9 else {
                throw CLIParseError.invalidValue("--angle must be finite and non-zero")
            }
            if let radius = options.radius {
                let minRadius = minSep / 2.0
                guard radius.isFinite, radius >= minRadius else {
                    throw CLIParseError.invalidValue(
                        "--radius must be at least \(Int(minRadius))pt"
                    )
                }
            }
            centerTarget = try resolveTarget(options.center, traits: options.traits, cindex: options.cindex)

        case .drag:
            guard let from = options.from, !from.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CLIParseError.missingRequiredOption("--from")
            }
            guard let to = options.to, !to.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CLIParseError.missingRequiredOption("--to")
            }
            fromTarget = try resolveTarget(from)
            toTarget = try resolveTarget(to)
            if let p0 = fromTarget.point, let p1 = toTarget.point {
                guard hypot(p1.x - p0.x, p1.y - p0.y) > 0.5 else {
                    throw CLIParseError.invalidValue("--from and --to must be distinct points")
                }
            }
        }

        return ForyGestureArgs(
            kind: options.kind.rawValue,
            center: centerTarget,
            fromTarget: fromTarget,
            toTarget: toTarget,
            scale: options.scale ?? 0,
            spread: options.spread ?? 0,
            angle: options.angle ?? 0,
            hasAngle: options.angle != nil,
            radius: options.radius ?? 0,
            duration: options.duration ?? 0,
            startHold: options.startHold ?? 0,
            hold: options.hold ?? -1,
            steps: options.steps ?? 0
        )
    }

    static func resolveInputTapTarget(_ tap: String?, traits: String?, cindex: Int32?) throws -> ForyTarget? {
        guard let tap, !tap.isEmpty else {
            if traits != nil || cindex != nil {
                throw CLIParseError.invalidValue("--traits or --cindex require --tap with a label target")
            }
            return nil
        }
        return try resolveTarget(tap, traits: traits, cindex: cindex)
    }

    static func resolveTarget(_ value: String?, traits: String? = nil, cindex: Int32? = nil) throws -> ForyTarget {
        guard let value, !value.isEmpty else {
            if traits != nil || cindex != nil {
                throw CLIParseError.invalidValue("traits or cindex require label target")
            }
            return ForyTarget()
        }
        if let point = try? pointPair(value, emptyDefault: 0) {
            if traits != nil || cindex != nil {
                throw CLIParseError.invalidValue("point target does not support traits or cindex")
            }
            return ForyTarget(label: "", point: point)
        }
        return ForyTarget(label: value, point: nil, traits: traits ?? "", cindex: cindex)
    }

    static func pointPair(_ value: String, emptyDefault: Double) throws -> ForyPoint {
        let parts = value.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            throw CLIParseError.invalidValue("Invalid point pair: \"\(value)\"")
        }
        let rawX = parts[0].trimmingCharacters(in: .whitespaces)
        let rawY = parts[1].trimmingCharacters(in: .whitespaces)
        let x = rawX.isEmpty ? emptyDefault : Double(rawX)
        let y = rawY.isEmpty ? emptyDefault : Double(rawY)
        guard let x, let y, x.isFinite, y.isFinite else {
            throw CLIParseError.invalidValue("Invalid point pair: \"\(value)\"")
        }
        return ForyPoint(x: x, y: y)
    }

    private static func requiredPayload<T>(_ payload: DriverCommandPayload?, as type: T.Type) throws -> T {
        let value: Any?
        switch payload {
        case .dom(let payload): value = payload
        case .waitFor(let payload): value = payload
        case .screenshot(let payload): value = payload
        case .screenshotCapture(let payload): value = payload
        case .element(let payload): value = payload
        case .swipe(let payload): value = payload
        case .gesture(let payload): value = payload
        case .alert(let payload): value = payload
        case .rotate(let payload): value = payload
        case nil: value = nil
        }
        guard let typed = value as? T else {
            throw CLIParseError.invalidValue("internal error: unexpected driver command payload")
        }
        return typed
    }
}
