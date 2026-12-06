import Darwin
import Foundation
import XCTest
import IOSUseProtocol
@testable import IOSUseCLI

final class DriverClientTests: XCTestCase {
    func testReplaceTextRejectsXCTestBeforeConnecting() {
        let client = DriverClient(port: 1)
        defer { client.close() }
        XCTAssertThrowsError(try client.replaceText(
            tap: nil, content: "", enter: false, traits: nil, cindex: nil
        )) { error in
            XCTAssertTrue(String(describing: error).contains("Mac backend"))
        }
    }

    func testClientReusesConnectionWithinInstance() throws {
        let server = try FakeDriverServer(responseCount: 2)
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.dom(raw: false)
        _ = try client.dom(raw: true)

        XCTAssertEqual(server.acceptCount, 1)
        XCTAssertEqual(server.requestCommands, ["dom", "dom"])
    }

    func testClientKeepsConnectionAfterNonFatalDriverError() throws {
        let fory = ForyRegistry.create()
        let okPayload = try fory.serialize(ForyDomPayload(app: "fake"))
        let errorPayload = try fory.serialize(ForyErrorPayload(
            category: IOSUseErrorCategory.lookup,
            code: IOSUseErrorCode.elementNotFound,
            phase: IOSUseErrorPhase.lookup,
            retryable: true,
            target: ForyTarget(label: "missing")
        ))
        let server = try FakeDriverServer(responses: [
            ForyResponseFrame(ok: false, error: "driver rejected request", payload: errorPayload),
            ForyResponseFrame(ok: true, payload: okPayload),
        ])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        XCTAssertThrowsError(try client.dom(raw: false)) { error in
            XCTAssertTrue(String(describing: error).contains("driver rejected request"))
        }
        _ = try client.dom(raw: true)

        XCTAssertEqual(server.acceptCount, 1)
        XCTAssertEqual(server.requestCommands, ["dom", "dom"])
    }

    func testClientClosesConnectionAfterFatalDriverError() throws {
        let fory = ForyRegistry.create()
        let okPayload = try fory.serialize(ForyDomPayload(app: "fake"))
        let errorPayload = try fory.serialize(ForyErrorPayload(
            category: IOSUseErrorCategory.timeout,
            code: IOSUseErrorCode.driverWatchdogTimeout,
            phase: IOSUseErrorPhase.dispatch,
            fatal: true
        ))
        let server = try FakeDriverServer(responses: [
            ForyResponseFrame(ok: false, error: "main thread stuck", payload: errorPayload),
            ForyResponseFrame(ok: true, payload: okPayload),
        ])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        XCTAssertThrowsError(try client.dom(raw: false)) { error in
            XCTAssertTrue(String(describing: error).contains("[driver_watchdog_timeout] main thread stuck"))
        }
        _ = try client.dom(raw: true)

        XCTAssertEqual(server.acceptCount, 2)
        XCTAssertEqual(server.requestCommands, ["dom", "dom"])
    }

    func testClientRejectsLegacyMessageOnlyDriverError() throws {
        let server = try FakeDriverServer(responses: [
            ForyResponseFrame(ok: false, error: "legacy driver error", payload: Data()),
        ])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        XCTAssertThrowsError(try client.dom(raw: false)) { error in
            XCTAssertTrue(String(describing: error).contains("invalid driver error payload"))
            XCTAssertTrue(String(describing: error).contains("empty payload"))
        }

        XCTAssertTrue(server.waitForDisconnect(timeout: 1.0))
    }

    func testClientSerializesWaitForLookupTargetFields() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyWaitForPayload())
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true, payload: payload)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.waitFor(label: "General", timeout: 1.5, traits: "Cell", cindex: -1)

        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(request.command, DriverCommand.waitFor.rawValue)
        let args = try fory.deserialize(request.payload, as: ForyWaitForArgs.self)
        XCTAssertEqual(args.target.label, "General")
        XCTAssertEqual(args.target.traits, "Cell")
        XCTAssertEqual(args.target.cindex, -1)
        XCTAssertEqual(args.timeout, 1.5)
        XCTAssertFalse(args.gone)
    }

    func testClientSerializesWaitForGone() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyWaitForPayload())
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true, payload: payload)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.waitFor(label: "Loading", timeout: 2, traits: nil, cindex: nil, gone: true)

        let request = try XCTUnwrap(server.requestFrames.first)
        let args = try fory.deserialize(request.payload, as: ForyWaitForArgs.self)
        XCTAssertEqual(args.target.label, "Loading")
        XCTAssertEqual(args.timeout, 2)
        XCTAssertTrue(args.gone)
        XCTAssertEqual(args.matchMode, IOSUseWaitForMatchMode.standard.rawValue)
    }

    func testSwipeDirectionValuesReachTheExistingWireField() throws {
        let directions: [(String?, Int32)] = [(nil, -1), ("forth", 0), ("back", 1), ("up", 2), ("down", 3), ("left", 4), ("right", 5)]
        let fory = ForyRegistry.create()
        let response = ForyResponseFrame(ok: true, payload: try fory.serialize(ForySwipePayload()))
        let server = try FakeDriverServer(responses: Array(repeating: response, count: directions.count))
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }
        for (direction, _) in directions {
            _ = try client.swipe(to: ForyTarget(), from: ForyTarget(label: "List"), find: ForyTarget(label: "Target"), distance: nil, dir: direction, traits: nil)
        }
        XCTAssertEqual(try server.requestFrames.map { try fory.deserialize($0.payload, as: ForySwipeArgs.self).dir }, directions.map { $0.1 })
    }

    func testClientUsesLongSocketDeadlineForLabelSwipe() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForySwipePayload())
        let server = try FakeDriverServer(
            responses: [ForyResponseFrame(ok: true, payload: payload)],
            responseDelay: 1.2
        )
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port), socketTimeoutSeconds: 1)
        defer { client.close() }

        _ = try client.swipe(
            to: ForyTarget(),
            from: ForyTarget(label: "Bluetooth"),
            find: ForyTarget(label: "Developer"),
            distance: nil,
            dir: nil,
            traits: nil,
            cindex: nil
        )

        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(request.command, DriverCommand.swipe.rawValue)
        let args = try fory.deserialize(request.payload, as: ForySwipeArgs.self)
        XCTAssertTrue(IOSUseProtocol.swipeFindsTarget(args))
        XCTAssertEqual(IOSUseProtocol.swipeSocketReadTimeoutSeconds(args), 62)
    }

    func testClientSerializesWaitForRegexAndUsesSharedLongWaitBudgets() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyWaitForPayload())
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true, payload: payload)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.waitFor(
            label: #"Loading \d+%"#,
            timeout: 55,
            traits: nil,
            cindex: nil,
            gone: true,
            matchMode: .regex
        )

        let request = try XCTUnwrap(server.requestFrames.first)
        let args = try fory.deserialize(request.payload, as: ForyWaitForArgs.self)
        XCTAssertEqual(args.timeout, 55)
        XCTAssertEqual(args.matchMode, IOSUseWaitForMatchMode.regex.rawValue)
        XCTAssertEqual(IOSUseProtocol.waitForWatchdogTimeoutSeconds(args.timeout), 65)
        XCTAssertEqual(IOSUseProtocol.waitForSocketReadTimeoutSeconds(args.timeout), 67)
        XCTAssertEqual(IOSUseProtocol.waitForWatchdogTimeoutSeconds(0), 20)
        XCTAssertEqual(IOSUseProtocol.waitForSocketReadTimeoutSeconds(0), 22)
    }

    func testClientSerializesDomWaitQuiescence() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyDomPayload())
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true, payload: payload)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.dom(raw: false, waitQuiescence: true)

        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(request.command, DriverCommand.dom.rawValue)
        let args = try fory.deserialize(request.payload, as: ForyDomArgs.self)
        XCTAssertFalse(args.raw)
        XCTAssertTrue(args.waitQuiescence)
    }

    func testClientUsesDistinctFailClosedCommandForAlertLabel()
        throws
    {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(
            ForyAlertPayload(
                dismissed: true,
                text: "Photo Access",
                button: "Allow Full Access",
                reason: "label"
            )
        )
        let server = try FakeDriverServer(
            responses: [
                ForyResponseFrame(ok: true, payload: payload),
            ]
        )
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.dismissAlert(
            index: nil,
            label: "Allow Full Access"
        )

        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(
            request.command,
            DriverCommand.dismissAlertByLabel.rawValue
        )
        let args = try fory.deserialize(
            request.payload,
            as: ForyDismissAlertByLabelArgs.self
        )
        XCTAssertEqual(args.label, "Allow Full Access")
    }

    func testRealDriverRejectsAlertIndexOutsideWireRangeBeforeIO() {
        let client = DriverClient(port: 1)
        defer { client.close() }

        XCTAssertThrowsError(
            try client.dismissAlert(
                index: Int(Int32.max) + 1,
                label: nil
            )
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue(
                    "dismissAlert --index is out of Int32 range for the active driver"
                )
            )
        }
    }

    func testDeviceTapMaterializesAbsentRatioAtForyBoundary() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyElementPayload())
        let server = try FakeDriverServer(
            responses: [ForyResponseFrame(ok: true, payload: payload)]
        )
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.tap(
            target: ForyTarget(label: "Continue"),
            traits: nil,
            cindex: nil,
            offset: nil,
            ratio: nil
        )

        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(request.command, DriverCommand.tap.rawValue)
        let args = try fory.deserialize(
            request.payload,
            as: ForyTapArgs.self
        )
        XCTAssertEqual(args.ratio.x, 0.5)
        XCTAssertEqual(args.ratio.y, 0.5)
    }

    func testClientSerializesWaitAppForegroundAndUsesSharedDeadlineBudget() throws {
        let fory = ForyRegistry.create()
        let responsePayload = try fory.serialize(ForyWaitAppForegroundPayload(
            expectedBundleId: "com.example.app",
            activeBundleId: "com.example.app",
            appState: IOSUseAppState.foreground.rawValue,
            snapshotReady: false,
            elapsed: 0.2
        ))
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true, payload: responsePayload)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        let result = try client.waitAppForeground(
            expectedBundleId: "com.example.app",
            timeout: 12,
            returnDom: false,
            waitForSnapshot: false
        )

        XCTAssertFalse(result.snapshotReady)
        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(request.command, DriverCommand.waitAppForeground.rawValue)
        let args = try fory.deserialize(request.payload, as: ForyWaitAppForegroundArgs.self)
        XCTAssertEqual(args.expectedBundleId, "com.example.app")
        XCTAssertEqual(args.timeout, 12)
        XCTAssertFalse(args.returnDom)
        XCTAssertFalse(args.waitForSnapshot)
        XCTAssertEqual(IOSUseProtocol.appForegroundWatchdogTimeoutSeconds(args.timeout), 22)
        XCTAssertEqual(IOSUseProtocol.appForegroundSocketReadTimeoutSeconds(args.timeout), 24)
    }

    func testClientSerializesAcceptedForegroundBundleIdsForURLDispatch() throws {
        let fory = ForyRegistry.create()
        let responsePayload = try fory.serialize(ForyWaitAppForegroundPayload(
            activeBundleId: "com.apple.mobilesafari",
            appState: IOSUseAppState.foreground.rawValue,
            snapshotReady: true,
            elapsed: 0.3
        ))
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true, payload: responsePayload)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        _ = try client.waitAppForeground(
            acceptedBundleIds: ["com.apple.mobilesafari", "com.example.browser"],
            timeout: 8,
            returnDom: true
        )

        let request = try XCTUnwrap(server.requestFrames.first)
        let args = try fory.deserialize(request.payload, as: ForyWaitAppForegroundArgs.self)
        XCTAssertEqual(args.expectedBundleId, "")
        XCTAssertEqual(args.acceptedBundleIds, ["com.apple.mobilesafari", "com.example.browser"])
        XCTAssertEqual(args.timeout, 8)
        XCTAssertTrue(args.returnDom)
    }

    func testLegacyDriverActivateUsesReadinessDeadlineBudget() throws {
        let fory = ForyRegistry.create()
        let server = try FakeDriverServer(responses: [ForyResponseFrame(ok: true)])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        try client.activateApp(bundleId: "com.example.app")

        let request = try XCTUnwrap(server.requestFrames.first)
        XCTAssertEqual(request.command, DriverCommand.activateApp.rawValue)
        let args = try fory.deserialize(request.payload, as: ForyActivateAppArgs.self)
        XCTAssertEqual(args.bundleId, "com.example.app")
        XCTAssertEqual(IOSUseProtocol.appForegroundSocketReadTimeoutSeconds(0), 22)
    }

    func testClientWritesCommandLogToCLILog() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyDomPayload(app: "fake"))
        let server = try FakeDriverServer(responses: [
            ForyResponseFrame(ok: true, payload: payload),
            ForyResponseFrame(ok: true, payload: payload),
        ])
        defer { server.stop() }
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("ios-use-cli-log-\(UUID().uuidString)")
        let logPath = tempRoot.appendingPathComponent("logs/cli.log").path
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let client = DriverClient(port: UInt16(server.port), cliLogPath: logPath)
        defer { client.close() }

        _ = try client.dom(raw: false)
        _ = try client.dom(raw: true)
        client.close()

        let log = try String(contentsOfFile: logPath, encoding: .utf8)
        XCTAssertTrue(log.contains("[cli-driver-connection] id="))
        XCTAssertTrue(log.contains("event=open"))
        XCTAssertTrue(log.contains("event=close"))
        XCTAssertTrue(log.contains("[cli-command] command=dom ok=true"))
        XCTAssertTrue(log.contains("command=dom ok=true connectionId="))
        XCTAssertTrue(log.contains("requestBytes="))
        XCTAssertTrue(log.contains("responseBytes="))
        let commandLines = log.split(separator: "\n").filter {
            $0.contains("[cli-command] command=dom ok=true connectionId=")
        }
        XCTAssertEqual(commandLines.count, 2)
        let connectionIDs = Set(commandLines.compactMap { line -> String? in
            guard let range = line.range(of: "connectionId=") else { return nil }
            return line[range.upperBound...].split(separator: " ").first.map(String.init)
        })
        XCTAssertEqual(connectionIDs.count, 1)
        if let connectionID = connectionIDs.first {
            XCTAssertTrue(log.contains("[cli-driver-connection] id=\(connectionID) event=open"))
            XCTAssertTrue(log.contains("[cli-driver-connection] id=\(connectionID) event=close"))
        }
        XCTAssertFalse(log.contains("[driver-perf]"))
        XCTAssertFalse(log.contains("[driver-response]"))
    }

    func testExplicitCloseSignalsEOFToServerPromptly() throws {
        let server = try FakeDriverServer(responseCount: 2)
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))

        _ = try client.dom(raw: false)

        XCTAssertFalse(server.waitForDisconnect(timeout: 0.1))
        client.close()

        XCTAssertTrue(server.waitForDisconnect(timeout: 1.0))
    }

    func testRealDeviceConnectDoesNotRetryBeforeSendingRequest() throws {
        var attempts = 0
        DriverClient.usbmuxConnectorForTesting = { _, _ in
            attempts += 1
            throw UsbmuxError.connectFailed(response: "driver not listening yet")
        }
        addTeardownBlock {
            DriverClient.usbmuxConnectorForTesting = nil
        }

        let client = DriverClient(udid: "REAL-CMD", deviceType: "real")
        defer { client.close() }

        XCTAssertThrowsError(try client.dom(raw: false)) { error in
            XCTAssertTrue(String(describing: error).contains("driver not listening yet"))
        }

        XCTAssertEqual(attempts, 1)
    }

    func testGestureClientDispatchTimeoutsAndUnknownCommandHint() throws {
        XCTAssertEqual(IOSUseProtocol.gestureWatchdogTimeoutSeconds(duration: 0.4, startHold: 0, hold: 0.07), 10)
        XCTAssertEqual(IOSUseProtocol.gestureSocketReadTimeoutSeconds(duration: 0.4, startHold: 0, hold: 0.07), 12)
        XCTAssertEqual(IOSUseProtocol.gestureWatchdogTimeoutSeconds(duration: 5.0, startHold: 1.0, hold: 0.5), 15)
        XCTAssertEqual(IOSUseProtocol.gestureSocketReadTimeoutSeconds(duration: 5.0, startHold: 1.0, hold: 0.5), 17)
        XCTAssertEqual(
            IOSUseProtocol.gestureWatchdogTimeoutSeconds(duration: .infinity, startHold: .infinity, hold: .infinity),
            99
        )

        let fory = ForyRegistry.create()
        let okPayload = try fory.serialize(ForyGesturePayload(
            kind: "pinch",
            fingerCount: 2,
            center: ForyPoint(x: 200, y: 400),
            scale: 2.0,
            spread: 140,
            endSpread: 280,
            angle: 45,
            duration: 0.4,
            hold: 0.07,
            steps: 25
        ))
        let unknownPayload = try fory.serialize(ForyErrorPayload(
            category: IOSUseErrorCategory.protocolFailure,
            code: IOSUseErrorCode.unknownCommand,
            phase: IOSUseErrorPhase.validation,
            retryable: false,
            fatal: false
        ))
        let server = try FakeDriverServer(responses: [
            ForyResponseFrame(ok: true, payload: okPayload),
            ForyResponseFrame(ok: false, error: "unknown command: gesture", payload: unknownPayload),
        ])
        defer { server.stop() }
        let client = DriverClient(port: UInt16(server.port))
        defer { client.close() }

        let args = ForyGestureArgs(kind: "pinch", scale: 2.0, duration: 0.4, hold: 0.07)
        let response = try client.gesture(args: args)
        XCTAssertEqual(response.kind, "pinch")
        XCTAssertEqual(response.endSpread, 280)
        XCTAssertEqual(server.requestCommands, ["gesture"])

        XCTAssertThrowsError(try client.gesture(args: args)) { error in
            guard case DriverClientError.driverError(let message, let payload) = error else {
                return XCTFail("Expected DriverClientError.driverError, got \(error)")
            }
            XCTAssertEqual(payload.code, IOSUseErrorCode.unknownCommand)
            XCTAssertFalse(payload.fatal)
            XCTAssertTrue(message.contains("driver.ipa"))
        }
    }
}
