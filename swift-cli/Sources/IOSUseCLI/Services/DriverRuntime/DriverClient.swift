#if os(Linux)
import Glibc
#else
import Darwin
#endif
import Foundation
import CoreFoundation
import IOSUseProtocol

enum DriverClientError: Error, CustomStringConvertible {
    case socketCreateFailed(Int32)
    case connectFailed(Int32)
    case connectFailedMessage(String, recoverable: Bool)
    case readFailed
    case writeFailed
    case invalidFrameLength
    case maxFrameSizeExceeded
    case invalidErrorPayload(String)
    case driverError(message: String, payload: ForyErrorPayload)

    var description: String {
        switch self {
        case .socketCreateFailed(let errno): return "socket create failed: \(errno)"
        case .connectFailed(let errno): return "driver TCP connect failed: \(errno). Check that the driver is running and its TCP endpoint is reachable."
        case .connectFailedMessage(let message, _): return "driver TCP connect failed: \(message)"
        case .readFailed: return "driver TCP read failed"
        case .writeFailed: return "driver TCP write failed"
        case .invalidFrameLength: return "invalid driver frame length"
        case .maxFrameSizeExceeded: return "driver frame exceeds max size"
        case .invalidErrorPayload(let message): return "invalid driver error payload: \(message)"
        case .driverError(let message, let payload):
            return formatDriverError(message: message, payload: payload)
        }
    }

    var isRecoverableConnectFailure: Bool {
        switch self {
        case .connectFailed:
            return true
        case .connectFailedMessage(_, let recoverable):
            return recoverable
        default:
            return false
        }
    }

}

protocol DriverCommandClient: AnyObject {
    func close()
    func observeDOM(_ args: ForyDomArgs) throws -> ForyDomPayload
    func dom(raw: Bool, waitQuiescence: Bool) throws -> ForyDomPayload
    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?) throws -> ForyWaitForPayload
    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?, gone: Bool) throws -> ForyWaitForPayload
    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?, gone: Bool, matchMode: IOSUseWaitForMatchMode) throws -> ForyWaitForPayload
    func screenshot() throws -> Data
    func screenshotCapture() throws -> ScreenshotCapture
    func tap(target: ForyTarget, traits: String?, cindex: Int32?, offset: ForyPoint?, ratio: ForyPoint?) throws -> ForyElementPayload
    func longPress(target: ForyTarget, durationMs: Int?, traits: String?, cindex: Int32?) throws -> ForyElementPayload
    func input(tap: ForyTarget?, content: String) throws -> ForyElementPayload
    func replaceText(tap: ForyTarget?, content: String, enter: Bool, traits: String?, cindex: Int32?) throws -> ForyElementPayload
    func input(
        tap: ForyTarget?,
        content: String,
        deleteCount: Int,
        enter: Bool,
        traits: String?,
        cindex: Int32?
    ) throws -> ForyElementPayload
    func swipe(to: ForyTarget, from: ForyTarget, find: ForyTarget, distance: Double?, dir: String?, traits: String?, cindex: Int32?) throws -> ForySwipePayload
    func gesture(args: ForyGestureArgs) throws -> ForyGesturePayload
    func activateApp(bundleId: String) throws
    func terminateApp(bundleId: String) throws
    func home() throws
    func rotate(orientation: IOSUseDeviceOrientation) throws -> ForyRotatePayload
    func dismissAlert(args: ForyDismissAlertArgs) throws -> ForyAlertPayload
    func proxyCAPush(caBase64: String) throws -> ForyProxyPayload
    func waitAppForeground(expectedBundleId: String, timeout: Double, returnDom: Bool, waitForSnapshot: Bool) throws -> ForyWaitAppForegroundPayload
    func waitAppForeground(acceptedBundleIds: [String], timeout: Double, returnDom: Bool) throws -> ForyWaitAppForegroundPayload
    func mediaImport(args: ForyMediaImportArgs) throws -> ForyMediaImportPayload
}

struct ScreenshotCapture {
    let jpeg: Data
    let pixelSize: ForyPoint?
    let logicalSize: ForyPoint?
    let scale: Double?
    let geometrySource: String?
    let warning: String?
    let performance: ScreenshotCapturePerformance?
    let snapshotGeneration: Int64?
    let captureGeneration: Int64?
    let runtimeEvidence: [String: PlayCoverRuntimeJSONValue]?

    init(
        jpeg: Data,
        pixelSize: ForyPoint? = nil,
        logicalSize: ForyPoint? = nil,
        scale: Double? = nil,
        geometrySource: String? = nil,
        warning: String? = nil,
        performance: ScreenshotCapturePerformance? = nil,
        snapshotGeneration: Int64? = nil,
        captureGeneration: Int64? = nil,
        runtimeEvidence:
            [String: PlayCoverRuntimeJSONValue]? = nil
    ) {
        self.jpeg = jpeg
        self.pixelSize = pixelSize
        self.logicalSize = logicalSize
        self.scale = scale
        self.geometrySource = geometrySource
        self.warning = warning
        self.performance = performance
        self.snapshotGeneration = snapshotGeneration
        self.captureGeneration = captureGeneration
        self.runtimeEvidence = runtimeEvidence
    }
}

struct ScreenshotCapturePerformance: Codable, Equatable {
    let screenshotElapsedMs: Int
    let displayInfoElapsedMs: Int?
    let displayInfoServiceElapsedMs: Int?
    let totalElapsedMs: Int
}

enum DriverCommandExecution {
    static var clientFactoryForTesting: ((SessionService.Info) -> DriverCommandClient)?
    static var playCoverClientFactoryForTesting:
        ((SessionService.Info) -> DriverCommandClient)?

    static func withLockedClient<T>(paths: IOSUsePaths, verbose: Bool = false, _ body: (DriverCommandClient) throws -> T) throws -> T {
        let session = LockedDriverClientSession(paths: paths, verbose: verbose)
        defer { session.close() }
        return try session.run(body)
    }
}

extension DriverCommandClient {
    func replaceText(tap: ForyTarget?, content: String, enter: Bool, traits: String?, cindex: Int32?) throws -> ForyElementPayload {
        throw CLIParseError.invalidValue("input --replace is supported only for native text fields on the Mac backend")
    }

    func observeDOM(_ args: ForyDomArgs) throws -> ForyDomPayload {
        try dom(raw: args.raw, waitQuiescence: args.waitQuiescence)
    }

    func rotate(orientation: IOSUseDeviceOrientation) throws -> ForyRotatePayload {
        throw CLIParseError.invalidValue("rotate is not supported by this driver client")
    }

    func input(
        tap: ForyTarget?,
        content: String,
        deleteCount: Int,
        enter: Bool,
        traits: String?,
        cindex: Int32?
    ) throws -> ForyElementPayload {
        _ = traits
        _ = cindex
        guard (0...1_048_576).contains(deleteCount) else {
            throw CLIParseError.invalidValue(
                "input delete count must be between 0 and 1048576"
            )
        }
        let deletePrefix = String(repeating: "\u{7F}", count: deleteCount)
        return try input(
            tap: tap,
            content: deletePrefix + content + (enter ? "\n" : "")
        )
    }

    func gesture(args: ForyGestureArgs) throws -> ForyGesturePayload {
        throw CLIParseError.invalidValue("gesture is not supported by this driver client")
    }

    func mediaImport(args: ForyMediaImportArgs) throws -> ForyMediaImportPayload {
        throw CLIParseError.invalidValue("media import is not supported by this driver client")
    }

    func waitAppForeground(expectedBundleId: String, timeout: Double, returnDom: Bool, waitForSnapshot: Bool = true) throws -> ForyWaitAppForegroundPayload {
        throw CLIParseError.invalidValue("waitAppForeground is not supported by this driver client")
    }

    func waitAppForeground(acceptedBundleIds: [String], timeout: Double, returnDom: Bool) throws -> ForyWaitAppForegroundPayload {
        switch acceptedBundleIds.count {
        case 0:
            return try waitAppForeground(expectedBundleId: "", timeout: timeout, returnDom: returnDom, waitForSnapshot: true)
        case 1:
            return try waitAppForeground(expectedBundleId: acceptedBundleIds[0], timeout: timeout, returnDom: returnDom, waitForSnapshot: true)
        default:
            throw CLIParseError.invalidValue("this driver client does not support multiple accepted foreground apps")
        }
    }

    func screenshotCapture() throws -> ScreenshotCapture {
        ScreenshotCapture(jpeg: try screenshot())
    }

    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?, gone: Bool) throws -> ForyWaitForPayload {
        guard !gone else {
            throw CLIParseError.invalidValue("waitFor --gone is not supported by this driver client")
        }
        return try waitFor(label: label, timeout: timeout, traits: traits, cindex: cindex)
    }

    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?, gone: Bool, matchMode: IOSUseWaitForMatchMode) throws -> ForyWaitForPayload {
        guard matchMode == .standard else {
            throw CLIParseError.invalidValue("waitFor --match is not supported by this driver client")
        }
        return try waitFor(label: label, timeout: timeout, traits: traits, cindex: cindex, gone: gone)
    }
}

final class LockedDriverClientSession {
    private let paths: IOSUsePaths
    private let verbose: Bool
    private var info: SessionService.Info?
    private var client: DriverCommandClient?
    private var didRecoverConnectFailure = false

    init(paths: IOSUsePaths, verbose: Bool = false) {
        self.paths = paths
        self.verbose = verbose
    }

    func run<T>(_ body: (DriverCommandClient) throws -> T) throws -> T {
        let lock = try lockedInfo()
        do {
            return try body(currentClient(for: lock))
        } catch {
            if let connection = lock.remoteConnection {
                guard Self.shouldRecoverRemoteFailure(error, lock: lock),
                      !didRecoverConnectFailure else {
                    throw error
                }
                didRecoverConnectFailure = true
                let recoveredLock = try relaunchRemoteDriver(for: lock, connection: connection)
                return try body(replaceClient(for: recoveredLock))
            }
#if os(macOS)
            guard lock.deviceType != PlayCoverSessionService.deviceType,
                  (error as? DriverClientError)?.isRecoverableConnectFailure == true,
                  !didRecoverConnectFailure else {
                throw error
            }
            didRecoverConnectFailure = true
            let recoveredLock = try relaunchDriver(for: lock)
            return try body(replaceClient(for: recoveredLock))
#else
            throw error
#endif
        }
    }

    static func shouldRecoverRemoteFailure(_ error: Error, lock: SessionService.Info) -> Bool {
        // Driver-only test fixtures have no holder process to relaunch.
        guard lock.holderPid != nil, let clientError = error as? DriverClientError else {
            return false
        }
        if clientError.isRecoverableConnectFailure {
            return true
        }
        switch clientError {
        case .readFailed, .writeFailed:
            // Behind a TCP forwarder (e.g., iproxy), connect succeeds even after
            // XCTest dies on the device and returns EOF on read/write. Brief grace
            // avoids mistaking a healthy slow socket timeout for a holder teardown race.
            if !RemoteDeviceService.isHolderReady(info: lock) {
                return true
            }
            _ = posixUsleep(150_000)
            return !RemoteDeviceService.isHolderReady(info: lock)
        default:
            return false
        }
    }

    func close() {
        closeClient()
    }

    private func lockedInfo() throws -> SessionService.Info {
        let lock = try SessionService.requireDriverLock(paths: paths)
        if let info, info != lock {
            closeClient()
            didRecoverConnectFailure = false
        }
        info = lock
        return lock
    }

    private func currentClient(for info: SessionService.Info) -> DriverCommandClient {
        if let client {
            return client
        }
        return replaceClient(for: info)
    }

    private func replaceClient(for info: SessionService.Info) -> DriverCommandClient {
        closeClient()
        let next: DriverCommandClient
#if os(macOS)
        if info.deviceType == PlayCoverSessionService.deviceType {
            next = DriverCommandExecution.playCoverClientFactoryForTesting?(info)
                ?? PlayCoverDriverClient(
                    session: info,
                    paths: paths
                )
        } else {
            next = DriverCommandExecution.clientFactoryForTesting?(info)
                ?? DriverClient(session: info, paths: paths)
        }
#else
        next = DriverCommandExecution.clientFactoryForTesting?(info)
            ?? DriverClient(session: info, paths: paths)
#endif
        client = next
        return next
    }

    private func relaunchRemoteDriver(
        for lock: SessionService.Info,
        connection: RemoteDeviceConnection
    ) throws -> SessionService.Info {
        closeClient()
        let probeFD: Int32
        do {
            probeFD = try TCPConnector.connect(
                host: connection.usbmux.host,
                port: connection.usbmux.port,
                timeoutSeconds: 2
            )
        } catch {
            let deviceFlag = paths.deviceID.map { " -d \($0)" } ?? ""
            throw CLIParseError.invalidValue(
                "Remote device transport is unreachable at \(connection.usbmux.host):\(connection.usbmux.port). "
                    + "Check that the provider lease and port forwarders are still running, "
                    + "or stop this session with `ios-use stop\(deviceFlag)`."
            )
        }
        _ = posixClose(probeFD)

        return try RemoteDeviceConnection.$current.withValue(connection) {
            try SessionOperationLock.withExclusiveLock(paths: paths) {
                guard let current = try SessionService.readDriverLockInfo(paths: paths),
                      current == lock else {
                    throw CLIParseError.invalidValue(
                        "Driver lifecycle changed before connection recovery; "
                            + "refusing to relaunch a stale session."
                    )
                }

                let holderResult = DriverLifecycleService
                    .terminateFullXCTestHolderIfNeeded(info: current, paths: paths)
                if holderResult != .notApplicable {
                    CLILogService.append(paths: paths, [
                        "[cli-lifecycle] Remote XCTest holder cleanup before relaunch: \(holderResult)",
                    ])
                }
                if let failure = DriverLifecycleService
                        .holderTerminationFailureMessage(result: holderResult, info: current) {
                    throw CLIParseError.invalidValue(failure)
                }

                let metadata = try DriverLifecycleService.launchRealDriverHolder(
                    udid: connection.udid,
                    bundleId: current.bundleId ?? connection.driverBundleID,
                    paths: paths,
                    verbose: verbose
                )
                let recoveredLock = current.applying(metadata)
                try SessionService.writeDriverLock(info: recoveredLock, paths: paths)
                CLILogService.append(paths: paths, [
                    "[cli-lifecycle] Recovered remote XCTest holder holderPid=\(recoveredLock.holderPid ?? -1) runnerPid=\(recoveredLock.runnerPid ?? -1)",
                ])
                info = recoveredLock
                return recoveredLock
            }
        }
    }

#if os(macOS)
    private func relaunchDriver(for lock: SessionService.Info) throws -> SessionService.Info {
        closeClient()
        return try SessionOperationLock.withExclusiveLock(paths: paths) {
            guard let current = try SessionService.readDriverLockInfo(
                paths: paths
            ),
                  current == lock else {
                throw CLIParseError.invalidValue(
                    "Driver lifecycle changed before connection recovery; "
                        + "refusing to relaunch a stale session."
                )
            }

            let holderResult =
                DriverLifecycleService
                    .terminateFullXCTestHolderIfNeeded(
                        info: current,
                        paths: paths
                    )
            if holderResult != .notApplicable {
                CLILogService.append(
                    paths: paths,
                    [
                        "[cli-lifecycle] XCTest holder cleanup before "
                            + "relaunch: \(holderResult)",
                    ]
                )
            }
            if let failure =
                    DriverLifecycleService
                        .holderTerminationFailureMessage(
                            result: holderResult,
                            info: current
                        ) {
                throw CLIParseError.invalidValue(failure)
            }
            let recoveredLock: SessionService.Info
            if let metadata = try SessionService.launchDriver(
                for: current,
                paths: paths,
                verbose: verbose
            ) {
                recoveredLock = current.applying(metadata)
                try SessionService.writeDriverLock(
                    info: recoveredLock,
                    paths: paths
                )
            } else {
                recoveredLock = current
            }
            info = recoveredLock
            return recoveredLock
        }
    }

#endif
    private func closeClient() {
        client?.close()
        client = nil
    }
}

private extension ForyTarget {
    func withLookup(traits: String?, cindex: Int32?) -> ForyTarget {
        ForyTarget(label: label, point: point, traits: traits ?? self.traits, cindex: cindex ?? self.cindex)
    }
}

final class DriverClient: DriverCommandClient {
    static var usbmuxConnectorForTesting: ((String, Int) throws -> Int32)?
    private static let connectionCounterLock = NSLock()
    private static var nextConnectionID = 1

    private let host: String
    private let port: UInt16
    private let udid: String?
    private let deviceType: String?
    private let cliLogPath: String?
    private let socketTimeoutSeconds: Int
    private let fory = ForyRegistry.create()
    private var fd: Int32?
    private var connectionID: Int?

    init(
        host: String = "127.0.0.1",
        port: UInt16 = IOSUseProtocol.defaultDriverPort,
        udid: String? = nil,
        deviceType: String? = nil,
        cliLogPath: String? = nil,
        socketTimeoutSeconds: Int = IOSUseProtocol.commandSocketReadTimeoutSeconds
    ) {
        self.host = host
        self.port = port
        self.udid = udid
        self.deviceType = deviceType
        self.cliLogPath = cliLogPath
        self.socketTimeoutSeconds = socketTimeoutSeconds
    }

    convenience init(
        session: SessionService.Info,
        paths: IOSUsePaths? = nil,
        socketTimeoutSeconds: Int = IOSUseProtocol.commandSocketReadTimeoutSeconds
    ) {
        self.init(
            host: session.driverHost ?? "127.0.0.1",
            port: UInt16(session.driverPort ?? Int(IOSUseProtocol.defaultDriverPort)),
            udid: session.udid,
            // Remote UI uses the provider endpoint directly, without local usbmux.
            deviceType: session.remoteConnection == nil ? session.deviceType : "tcp",
            cliLogPath: paths.map { CLILogService.logPath(paths: $0) },
            socketTimeoutSeconds: socketTimeoutSeconds
        )
    }

    deinit {
        close()
    }

    func close() {
        if let fd {
            appendDriverConnectionLog(event: "close", connectionID: connectionID, fd: fd)
            _ = shutdown(fd, Int32(SHUT_RDWR))
            _ = posixClose(fd)
            self.fd = nil
            self.connectionID = nil
        }
    }

    func observeDOM(_ args: ForyDomArgs) throws -> ForyDomPayload {
        try send(DomCommand.self, args: args)
    }

    func dom(raw: Bool, waitQuiescence: Bool = false) throws -> ForyDomPayload {
        try send(DomCommand.self, args: ForyDomArgs(raw: raw, waitQuiescence: waitQuiescence))
    }

    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32? = nil) throws -> ForyWaitForPayload {
        try waitFor(label: label, timeout: timeout, traits: traits, cindex: cindex, gone: false)
    }

    func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32? = nil, gone: Bool) throws -> ForyWaitForPayload {
        try waitFor(label: label, timeout: timeout, traits: traits, cindex: cindex, gone: gone, matchMode: .standard)
    }

    func waitFor(
        label: String,
        timeout: Double?,
        traits: String?,
        cindex: Int32? = nil,
        gone: Bool,
        matchMode: IOSUseWaitForMatchMode
    ) throws -> ForyWaitForPayload {
        let requestedTimeout = timeout ?? 0
        let args = ForyWaitForArgs(
            target: ForyTarget(label: label, traits: traits ?? "", cindex: cindex),
            timeout: requestedTimeout,
            gone: gone,
            matchMode: matchMode.rawValue
        )
        let payload = try fory.serialize(args)
        let response = try sendRawPayload(
            command: WaitForCommand.command.rawValue,
            payload: payload,
            responseTimeoutSeconds: IOSUseProtocol.waitForSocketReadTimeoutSeconds(requestedTimeout)
        )
        return try fory.deserialize(response, as: ForyWaitForPayload.self)
    }

    func screenshot() throws -> Data {
        try screenshotCapture().jpeg
    }

    func screenshotCapture() throws -> ScreenshotCapture {
        let payload = try sendRawPayload(command: DriverCommand.screenshot.rawValue, payload: Data())
        let decoded = try fory.deserialize(payload, as: ForyScreenshotPayload.self)
        let logicalSize = decoded.logicalSize.x > 0 && decoded.logicalSize.y > 0
            ? decoded.logicalSize
            : nil
        let scale = decoded.scale > 0 ? decoded.scale : nil
        return ScreenshotCapture(jpeg: decoded.jpeg, logicalSize: logicalSize, scale: scale)
    }

    func tap(target: ForyTarget, traits: String?, cindex: Int32? = nil, offset: ForyPoint?, ratio: ForyPoint?) throws -> ForyElementPayload {
        let deviceRatio = ratio ?? ForyPoint(
            x: IOSUseProtocol.defaultTargetRatio,
            y: IOSUseProtocol.defaultTargetRatio
        )
        return try send(
            TapCommand.self,
            args: ForyTapArgs(
                target: target.withLookup(
                    traits: traits,
                    cindex: cindex
                ),
                offset: offset,
                ratio: deviceRatio
            )
        )
    }

    func longPress(target: ForyTarget, durationMs: Int?, traits: String?, cindex: Int32? = nil) throws -> ForyElementPayload {
        let durationSeconds = durationMs.map { Double($0) / 1000.0 } ?? 0
        return try send(LongPressCommand.self, args: ForyLongPressArgs(target: target.withLookup(traits: traits, cindex: cindex), duration: durationSeconds))
    }

    func input(tap: ForyTarget?, content: String) throws -> ForyElementPayload {
        try input(
            tap: tap,
            content: content,
            deleteCount: 0,
            enter: false,
            traits: nil,
            cindex: nil
        )
    }

    func input(
        tap: ForyTarget?,
        content: String,
        deleteCount: Int,
        enter: Bool,
        traits: String?,
        cindex: Int32?
    ) throws -> ForyElementPayload {
        guard (0...1_048_576).contains(deleteCount) else {
            throw CLIParseError.invalidValue(
                "input delete count must be between 0 and 1048576"
            )
        }
        let payload = try fory.serialize(
            ForyInputArgs(
                target: (tap ?? ForyTarget()).withLookup(
                    traits: traits,
                    cindex: cindex
                ),
                content: content,
                deleteCount: Int32(deleteCount),
                enter: enter
            )
        )
        let response = try sendRawPayload(
            command: InputCommand.command.rawValue,
            payload: payload
        )
        return try fory.deserialize(
            response,
            as: ForyElementPayload.self
        )
    }

    func swipe(to: ForyTarget, from: ForyTarget, find: ForyTarget, distance: Double?, dir: String?, traits: String?, cindex: Int32? = nil) throws -> ForySwipePayload {
        guard let direction = IOSUseSwipeDirection(argument: dir) else {
            throw CLIParseError.invalidValue("Invalid swipe direction")
        }
        let args = ForySwipeArgs(
            toTarget: to.label.isEmpty ? to : to.withLookup(traits: traits, cindex: cindex),
            fromTarget: from,
            findTarget: find.label.isEmpty ? find : find.withLookup(traits: traits, cindex: cindex),
            distance: distance ?? 0,
            dir: direction.rawValue
        )
        let payload = try fory.serialize(args)
        let response = try sendRawPayload(
            command: SwipeCommand.command.rawValue,
            payload: payload,
            responseTimeoutSeconds: IOSUseProtocol.swipeSocketReadTimeoutSeconds(args)
        )
        return try fory.deserialize(response, as: ForySwipePayload.self)
    }

    func gesture(args: ForyGestureArgs) throws -> ForyGesturePayload {
        let payload = try fory.serialize(args)
        do {
            let response = try sendRawPayload(
                command: GestureCommand.command.rawValue,
                payload: payload,
                responseTimeoutSeconds: IOSUseProtocol.gestureSocketReadTimeoutSeconds(args)
            )
            return try fory.deserialize(response, as: ForyGesturePayload.self)
        } catch let DriverClientError.driverError(message, errorPayload)
            where errorPayload.code == IOSUseErrorCode.unknownCommand {
            let hint = "The active Driver IPA does not support `gesture`. Update driver.ipa/driver-sim.ipa to match the CLI version and restart the session."
            throw DriverClientError.driverError(
                message: "\(message). \(hint)",
                payload: errorPayload
            )
        }
    }

    func activateApp(bundleId: String) throws {
        let payload = try fory.serialize(ForyActivateAppArgs(bundleId: bundleId))
        _ = try sendRawPayload(
            command: ActivateAppCommand.command.rawValue,
            payload: payload,
            responseTimeoutSeconds: IOSUseProtocol.appForegroundSocketReadTimeoutSeconds(0)
        )
    }

    func terminateApp(bundleId: String) throws {
        _ = try sendRaw(TerminateAppCommand.self, args: ForyTerminateAppArgs(bundleId: bundleId))
    }

    func home() throws {
        _ = try sendRawPayload(command: DriverCommand.home.rawValue, payload: Data())
    }

    func rotate(orientation: IOSUseDeviceOrientation) throws -> ForyRotatePayload {
        try send(RotateCommand.self, args: ForyRotateArgs(orientation: orientation.rawValue))
    }

    func dismissAlert(args: ForyDismissAlertArgs) throws -> ForyAlertPayload {
        let payload = try fory.serialize(args)
        let response = try sendRawPayload(
            command: DismissAlertCommand.command.rawValue,
            payload: payload,
            responseTimeoutSeconds: IOSUseProtocol.dismissAlertSocketReadTimeoutSeconds(args.wait)
        )
        return try fory.deserialize(response, as: ForyAlertPayload.self)
    }

    // Compatibility for callers compiled against the branch's pre-1.3.4
    // alert helpers. Public CLI requests use the unified args method above.
    func dismissAlert(index: Int?) throws -> ForyAlertPayload {
        try dismissAlert(index: index, label: nil)
    }

    func dismissAlert(
        index: Int?,
        label: String?
    ) throws -> ForyAlertPayload {
        if let label {
            return try send(
                DismissAlertByLabelCommand.self,
                args: ForyDismissAlertByLabelArgs(label: label)
            )
        }
        let wireIndex: Int32
        let selection: IOSUseAlertSelectionMode
        if let index {
            guard let exactIndex = Int32(exactly: index) else {
                throw CLIParseError.invalidValue(
                    "dismissAlert --index is out of Int32 range for the active driver"
                )
            }
            wireIndex = exactIndex
            selection = .index
        } else {
            wireIndex = -1
            selection = .onlyButton
        }
        return try dismissAlert(args: ForyDismissAlertArgs(
            selection: selection.rawValue,
            index: wireIndex
        ))
    }

    func proxyCAPush(caBase64: String) throws -> ForyProxyPayload {
        try send(ProxyCAPushCommand.self, args: ForyProxyCAPushArgs(caBase64: caBase64))
    }

    func waitAppForeground(expectedBundleId: String, timeout: Double = 0, returnDom: Bool, waitForSnapshot: Bool = true) throws -> ForyWaitAppForegroundPayload {
        let args = ForyWaitAppForegroundArgs(
            expectedBundleId: expectedBundleId,
            timeout: timeout,
            returnDom: returnDom,
            waitForSnapshot: waitForSnapshot
        )
        return try waitAppForeground(args: args, timeout: timeout)
    }

    func waitAppForeground(acceptedBundleIds: [String], timeout: Double = 0, returnDom: Bool) throws -> ForyWaitAppForegroundPayload {
        let args = ForyWaitAppForegroundArgs(
            acceptedBundleIds: acceptedBundleIds,
            timeout: timeout,
            returnDom: returnDom
        )
        return try waitAppForeground(args: args, timeout: timeout)
    }

    private func waitAppForeground(args: ForyWaitAppForegroundArgs, timeout: Double) throws -> ForyWaitAppForegroundPayload {
        let payload = try fory.serialize(args)
        let response = try sendRawPayload(
            command: WaitAppForegroundCommand.command.rawValue,
            payload: payload,
            responseTimeoutSeconds: IOSUseProtocol.appForegroundSocketReadTimeoutSeconds(timeout)
        )
        return try fory.deserialize(response, as: ForyWaitAppForegroundPayload.self)
    }

    func mediaImport(args: ForyMediaImportArgs) throws -> ForyMediaImportPayload {
        let payload = try fory.serialize(args)
        let response = try sendRawPayload(
            command: MediaImportCommand.command.rawValue,
            payload: payload,
            responseTimeoutSeconds: IOSUseProtocol.mediaImportSocketReadTimeoutSeconds
        )
        return try fory.deserialize(response, as: ForyMediaImportPayload.self)
    }

    private func send<B: DriverCommandBinding>(_ binding: B.Type, args: B.Args) throws -> B.Payload {
        let payload = try sendRaw(binding, args: args)
        return try fory.deserialize(payload, as: B.Payload.self)
    }

    private func sendRaw<B: DriverCommandBinding>(_ binding: B.Type, args: B.Args) throws -> Data {
        let payload = try fory.serialize(args)
        return try sendRawPayload(command: binding.command.rawValue, payload: payload)
    }

    private func sendRawPayload(command: String, payload: Data, responseTimeoutSeconds: Int? = nil) throws -> Data {
        let startedAt = CFAbsoluteTimeGetCurrent()
        var requestBytes = 0
        var responseBytes = 0
        var loggedResponse = false
        var didUseConnection = false
        var commandConnectionID: Int?
        do {
            let frameData = try fory.serialize(ForyRequestFrame(command: command, payload: payload))
            requestBytes = frameData.count
            guard frameData.count <= IOSUseProtocol.maxFrameSizeBytes else {
                throw DriverClientError.maxFrameSizeExceeded
            }
            let fd = try connectedFD()
            configureSocketTimeout(fd, seconds: responseTimeoutSeconds ?? socketTimeoutSeconds)
            didUseConnection = true
            commandConnectionID = connectionID
            try writeLengthPrefixed(fd, data: frameData)
            let responseData = try readLengthPrefixed(fd)
            responseBytes = responseData.count
            let response = try fory.deserialize(responseData, as: ForyResponseFrame.self)
            if response.ok {
                appendDriverCommandLog(
                    command: command,
                    connectionID: commandConnectionID,
                    ok: true,
                    error: "",
                    requestBytes: requestBytes,
                    responseBytes: responseBytes,
                    elapsedMs: elapsedMilliseconds(since: startedAt)
                )
                loggedResponse = true
                return response.payload
            }

            let errorPayload: ForyErrorPayload
            do {
                guard !response.payload.isEmpty else {
                    throw DriverClientError.invalidErrorPayload("empty payload for failed command '\(command)'")
                }
                errorPayload = try fory.deserialize(response.payload, as: ForyErrorPayload.self)
                guard !errorPayload.category.isEmpty,
                      !errorPayload.code.isEmpty,
                      !errorPayload.phase.isEmpty else {
                    throw DriverClientError.invalidErrorPayload("missing category, code, or phase for failed command '\(command)'")
                }
            } catch let error as DriverClientError {
                throw error
            } catch {
                throw DriverClientError.invalidErrorPayload("\(error)")
            }
            appendDriverCommandLog(
                command: command,
                connectionID: commandConnectionID,
                ok: false,
                error: "[\(errorPayload.code)] \(response.error)",
                requestBytes: requestBytes,
                responseBytes: responseBytes,
                elapsedMs: elapsedMilliseconds(since: startedAt)
            )
            loggedResponse = true
            if errorPayload.fatal {
                close()
            }
            throw DriverClientError.driverError(message: response.error, payload: errorPayload)
        } catch {
            if !loggedResponse {
                appendDriverCommandLog(
                    command: command,
                    connectionID: commandConnectionID,
                    ok: false,
                    error: "\(error)",
                    requestBytes: requestBytes,
                    responseBytes: responseBytes,
                    elapsedMs: elapsedMilliseconds(since: startedAt)
                )
            }
            if didUseConnection && shouldCloseConnection(after: error) {
                close()
            }
            throw error
        }
    }

    private func appendDriverCommandLog(
        command: String,
        connectionID: Int?,
        ok: Bool,
        error: String,
        requestBytes: Int,
        responseBytes: Int,
        elapsedMs: Int
    ) {
        guard let cliLogPath else { return }
        let status = ok ? "ok=true" : "ok=false error=\(error)"
        let connection = connectionID.map { " connectionId=\($0)" } ?? ""
        let lines = [
            "[cli-command] command=\(command) \(status)\(connection) requestBytes=\(requestBytes) responseBytes=\(responseBytes) elapsed=\(elapsedMs)ms"
        ]
        CLILogService.append(logPath: cliLogPath, lines)
    }

    private func appendDriverConnectionLog(
        event: String,
        connectionID: Int?,
        fd: Int32
    ) {
        guard let cliLogPath, let connectionID else { return }
        CLILogService.append(logPath: cliLogPath, [
            "[cli-driver-connection] id=\(connectionID) event=\(event) fd=\(fd)"
        ])
    }

    private func elapsedMilliseconds(since startedAt: CFAbsoluteTime) -> Int {
        Int((CFAbsoluteTimeGetCurrent() - startedAt) * IOSUseProtocol.millisecondsPerSecond)
    }

    private func connectedFD() throws -> Int32 {
        if let fd {
            return fd
        }
        let newFD = try connect()
        fd = newFD
        connectionID = Self.allocateConnectionID()
        appendDriverConnectionLog(event: "open", connectionID: connectionID, fd: newFD)
        return newFD
    }

    private static func allocateConnectionID() -> Int {
        connectionCounterLock.lock()
        defer { connectionCounterLock.unlock() }
        let id = nextConnectionID
        nextConnectionID += 1
        return id
    }

    private func shouldCloseConnection(after error: Error) -> Bool {
        switch error {
        case DriverClientError.driverError(_, let payload):
            return payload.fatal
        default:
            return true
        }
    }

    private func connect() throws -> Int32 {
#if os(macOS)
        if deviceType == "real", let udid {
            return try connectRealDeviceOnce(udid: udid)
        }
#endif

        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = posixStreamSocketType
        hints.ai_protocol = Int32(IPPROTO_TCP)
        var addresses: UnsafeMutablePointer<addrinfo>?
        let result = getaddrinfo(host, String(port), &hints, &addresses)
        guard result == 0, let first = addresses else {
            throw DriverClientError.connectFailedMessage(
                "Cannot resolve \(host): \(String(cString: gai_strerror(result)))",
                recoverable: false
            )
        }
        defer { freeaddrinfo(first) }
        var next: UnsafeMutablePointer<addrinfo>? = first
        var lastError = ECONNREFUSED
        while let address = next {
            next = address.pointee.ai_next
            let fd = socket(address.pointee.ai_family, posixStreamSocketType, Int32(IPPROTO_TCP))
            guard fd >= 0 else { lastError = errno; continue }
            configureSocket(fd)
            if posixConnect(fd, address.pointee.ai_addr, address.pointee.ai_addrlen, timeoutSeconds: 10) {
                return fd
            }
            lastError = errno
            _ = posixClose(fd)
        }
        throw DriverClientError.connectFailed(lastError)
    }

#if os(macOS)
    private func connectRealDeviceOnce(udid: String) throws -> Int32 {
        do {
            let connector = Self.usbmuxConnectorForTesting ?? { try Usbmux.connect(udid: $0, port: $1) }
            let fd = try connector(udid, Int(port))
            configureSocket(fd)
            return fd
        } catch let error as DriverClientError {
            throw error
        } catch let error as UsbmuxError {
            switch error {
            case .connectFailed:
                throw DriverClientError.connectFailedMessage(error.description, recoverable: true)
            default:
                throw DriverClientError.connectFailedMessage(error.description, recoverable: false)
            }
        } catch {
            throw DriverClientError.connectFailedMessage(
                String(describing: error),
                recoverable: false
            )
        }
    }

#endif
    private func configureSocket(_ fd: Int32) {
        var noDelay: Int32 = 1
        setsockopt(fd, Int32(IPPROTO_TCP), TCP_NODELAY, &noDelay, socklen_t(MemoryLayout<Int32>.size))
#if os(macOS)
        var noSigPipe: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))
#endif
        configureSocketTimeout(fd, seconds: socketTimeoutSeconds)
    }

    private func configureSocketTimeout(_ fd: Int32, seconds: Int) {
        var timeout = timeval(tv_sec: time_t(seconds), tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    }

    private func readLengthPrefixed(_ fd: Int32) throws -> Data {
        var lengthBytes = [UInt8](repeating: 0, count: 4)
        try readExact(fd, into: &lengthBytes, count: 4)
        let length = Int((UInt32(lengthBytes[0]) << 24) | (UInt32(lengthBytes[1]) << 16) | (UInt32(lengthBytes[2]) << 8) | UInt32(lengthBytes[3]))
        guard length > 0 else { throw DriverClientError.invalidFrameLength }
        guard length <= IOSUseProtocol.maxFrameSizeBytes else { throw DriverClientError.maxFrameSizeExceeded }

        var data = Data(count: length)
        try data.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress else { throw DriverClientError.readFailed }
            try readExact(fd, into: base, count: length)
        }
        return data
    }

    private func writeLengthPrefixed(_ fd: Int32, data: Data) throws {
        guard data.count <= IOSUseProtocol.maxFrameSizeBytes else { throw DriverClientError.maxFrameSizeExceeded }
        var length = UInt32(data.count).bigEndian
        try withUnsafeBytes(of: &length) { buffer in
            guard let base = buffer.baseAddress else { throw DriverClientError.writeFailed }
            try writeExact(fd, base, count: 4)
        }
        try data.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { throw DriverClientError.writeFailed }
            try writeExact(fd, base, count: data.count)
        }
    }

    private func readExact(_ fd: Int32, into buffer: inout [UInt8], count: Int) throws {
        try buffer.withUnsafeMutableBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else { throw DriverClientError.readFailed }
            try readExact(fd, into: base, count: count)
        }
    }

    private func readExact(_ fd: Int32, into pointer: UnsafeMutableRawPointer, count: Int) throws {
        var offset = 0
        while offset < count {
            let n = read(fd, pointer.advanced(by: offset), count - offset)
            if n < 0 {
                if errno == EINTR { continue }
                throw DriverClientError.readFailed
            }
            if n == 0 { throw DriverClientError.readFailed }
            offset += n
        }
    }

    private func writeExact(_ fd: Int32, _ pointer: UnsafeRawPointer, count: Int) throws {
        var offset = 0
        while offset < count {
            let n = posixSocketWrite(fd, pointer.advanced(by: offset), count - offset)
            if n < 0 {
                if errno == EINTR { continue }
                throw DriverClientError.writeFailed
            }
            if n == 0 { throw DriverClientError.writeFailed }
            offset += n
        }
    }
}

func formatDriverError(message: String, payload: ForyErrorPayload) -> String {
    var lines = ["[\(payload.code)] \(message)"]
    if let target = payload.target {
        lines.append("target: \(formatDriverErrorTarget(target))")
    }
    if !payload.suggestions.isEmpty {
        lines.append("suggestions: \(payload.suggestions.joined(separator: ", "))")
    }
    if let alert = payload.alert {
        let context = [alert.surface, alert.kind].filter { !$0.isEmpty }.joined(separator: " ")
        if !context.isEmpty {
            lines.append("Alert: \(context)")
        }
        if !alert.text.isEmpty {
            lines.append("  text: \(alert.text)")
        }
        if !alert.buttons.isEmpty {
            let shown = alert.buttons.count
            let total = max(Int(alert.buttonCount), shown)
            lines.append(shown == total ? "Candidates:" : "Candidates (showing \(shown) of \(total)):")
            lines.append(contentsOf: alert.buttons.map { button in
                let identifier = button.identifier.isEmpty ? "" : " id=\"\(button.identifier)\""
                let frame = button.frame.map {
                    "[\($0.x),\($0.y),\($0.w),\($0.h)]"
                } ?? "[]"
                return "  [\(button.queryIndex)] \"\(button.label)\"\(identifier) hittable=\(button.hittable) frame=\(frame)"
            })
        }
    }
    if !payload.candidates.isEmpty {
        let shown = payload.candidates.count
        let total = max(Int(payload.candidateCount), shown)
        lines.append(shown == total ? "candidates:" : "candidates (showing \(shown) of \(total)):")
        lines.append(contentsOf: payload.candidates.map { "  \(formatDriverErrorCandidate($0))" })
    }
    return lines.joined(separator: "\n")
}

func formatDriverErrorTarget(_ target: ForyTarget) -> String {
    var parts: [String] = []
    if !target.label.isEmpty {
        parts.append("label=\"\(target.label)\"")
    }
    if let point = target.point {
        parts.append("point=[\(point.x),\(point.y)]")
    }
    if !target.traits.isEmpty {
        parts.append("traits=\"\(target.traits)\"")
    }
    if let cindex = target.cindex {
        parts.append("cindex=\(cindex)")
    }
    return parts.isEmpty ? "unspecified" : parts.joined(separator: " ")
}

func formatDriverErrorCandidate(_ candidate: ForyErrorCandidate) -> String {
    let match = candidate.element
    let ancestors = match.ancestors.joined(separator: " > ")
    let type = IOSUseElementTypes.displayName(rawType: match.elemType)
    let flags = match.traits.dropFirst().joined(separator: ",")
    let flagSuffix = flags.isEmpty ? "" : " [\(flags)]"
    let display = match.value.isEmpty ? match.label : "\(match.label)=\(match.value)"
    let frame = match.rect.map { "[\($0.x),\($0.y),\($0.w),\($0.h)]" } ?? "[]"
    let context = ancestors.isEmpty ? "" : "[\(ancestors)] "
    let rejection = candidate.rejectedBy.isEmpty ? "" : " rejected=\(candidate.rejectedBy.joined(separator: ","))"
    return "\(context)\(type)\(flagSuffix) \"\(display)\" \(frame)\(rejection)"
}
