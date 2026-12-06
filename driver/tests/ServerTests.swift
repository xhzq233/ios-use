import Darwin
import Foundation
import XCTest

final class ServerTests: XCTestCase {
    func testExpiredRunningCommandCannotStartAnotherGesture() throws {
        let deadline = DispatchTime.now() + .milliseconds(10)
        var injected = 0
        XCTAssertThrowsError(try CommandDeadline.withDeadline(deadline) {
            // Model a native idle wait returning after the outer watchdog.
            Thread.sleep(forTimeInterval: 0.03)
            try CommandDeadline.check()
            injected += 1
        })
        XCTAssertEqual(injected, 0)
        XCTAssertNil(CommandDeadline.current)
        // A later command gets its own deadline rather than inheriting expiry.
        try CommandDeadline.withDeadline(.now() + .seconds(1)) {
            try CommandDeadline.check()
            injected += 1
        }
        XCTAssertEqual(injected, 1)
    }

    override func tearDown() {
        DriverServer.shared.stop()
        super.tearDown()
    }

    func testStop_DoesNotDeadlockWhenServerIsIdle() {
        let sem = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            DriverServer.shared.stop()
            sem.signal()
        }

        XCTAssertEqual(sem.wait(timeout: .now() + .seconds(1)), .success)
    }

    func testWaitForInvocationDerivesWatchdogFromRequestedDeadline() throws {
        let args = ForyWaitForArgs(target: ForyTarget(label: "Loading"), timeout: 55, gone: true)
        let payload = try ForyRegistry.create().serialize(args)
        let invocation = try CommandInvocation(name: .waitFor, payload: payload, codec: Codec.Context())

        XCTAssertEqual(invocation.watchdogTimeoutSeconds, 65)
        XCTAssertEqual(IOSUseProtocol.waitForSocketReadTimeoutSeconds(args.timeout), 67)
    }

    func testWaitForInvocationBoundsMalformedWatchdogDeadline() throws {
        let args = ForyWaitForArgs(target: ForyTarget(label: "Loading"), timeout: .infinity)
        let payload = try ForyRegistry.create().serialize(args)
        let invocation = try CommandInvocation(name: .waitFor, payload: payload, codec: Codec.Context())

        XCTAssertEqual(invocation.watchdogTimeoutSeconds, 310)
        XCTAssertEqual(IOSUseProtocol.waitForSocketReadTimeoutSeconds(args.timeout), 312)
    }

    func testWaitAppForegroundInvocationDerivesWatchdogFromRequestedDeadline() throws {
        let args = ForyWaitAppForegroundArgs(
            expectedBundleId: "com.example.app",
            timeout: 12,
            returnDom: false,
            waitForSnapshot: false
        )
        let payload = try ForyRegistry.create().serialize(args)
        let invocation = try CommandInvocation(
            name: .waitAppForeground,
            payload: payload,
            codec: Codec.Context()
        )

        let decoded = try ForyRegistry.create().deserialize(payload, as: ForyWaitAppForegroundArgs.self)
        XCTAssertFalse(decoded.waitForSnapshot)
        XCTAssertFalse(decoded.returnDom)
        XCTAssertEqual(invocation.watchdogTimeoutSeconds, 22)
        XCTAssertEqual(IOSUseProtocol.appForegroundSocketReadTimeoutSeconds(args.timeout), 24)
    }

    func testWaitAppForegroundInvocationBoundsMalformedWatchdogDeadline() throws {
        let args = ForyWaitAppForegroundArgs(timeout: .infinity)
        let payload = try ForyRegistry.create().serialize(args)
        let invocation = try CommandInvocation(
            name: .waitAppForeground,
            payload: payload,
            codec: Codec.Context()
        )

        XCTAssertEqual(invocation.watchdogTimeoutSeconds, 310)
        XCTAssertEqual(IOSUseProtocol.appForegroundSocketReadTimeoutSeconds(args.timeout), 312)
    }

    func testDismissAlertInvocationDerivesAndBoundsWatchdogFromWait() throws {
        for (wait, expectedWatchdog, expectedSocket) in [
            (3.0, 10.0, 12),
            (20.0, 22.0, 24),
            (Double.infinity, 32.0, 34),
        ] {
            let args = ForyDismissAlertArgs(wait: wait)
            let payload = try ForyRegistry.create().serialize(args)
            let invocation = try CommandInvocation(
                name: .dismissAlert,
                payload: payload,
                codec: Codec.Context()
            )

            XCTAssertEqual(invocation.watchdogTimeoutSeconds, expectedWatchdog)
            XCTAssertEqual(
                IOSUseProtocol.dismissAlertSocketReadTimeoutSeconds(args.wait),
                expectedSocket
            )
        }
    }

    func testGestureInvocationDecodesAndDerivesWatchdogTimeout() throws {
        let shortArgs = ForyGestureArgs(kind: "pinch", scale: 2.0, duration: 0.4, hold: 0.07)
        let shortPayload = try ForyRegistry.create().serialize(shortArgs)
        let shortInvocation = try CommandInvocation(name: .gesture, payload: shortPayload, codec: Codec.Context())
        XCTAssertEqual(shortInvocation.watchdogTimeoutSeconds, 10)
        XCTAssertEqual(IOSUseProtocol.gestureSocketReadTimeoutSeconds(shortArgs), 12)

        let longArgs = ForyGestureArgs(kind: "drag", duration: 6.0, startHold: 2.0, hold: 0.5)
        let longPayload = try ForyRegistry.create().serialize(longArgs)
        let longInvocation = try CommandInvocation(name: .gesture, payload: longPayload, codec: Codec.Context())
        XCTAssertEqual(longInvocation.watchdogTimeoutSeconds, 17)
        XCTAssertEqual(IOSUseProtocol.gestureSocketReadTimeoutSeconds(longArgs), 19)

        let hugeArgs = ForyGestureArgs(kind: "pinch", scale: 2.0, duration: .infinity, hold: .infinity)
        let hugePayload = try ForyRegistry.create().serialize(hugeArgs)
        let hugeInvocation = try CommandInvocation(name: .gesture, payload: hugePayload, codec: Codec.Context())
        XCTAssertEqual(hugeInvocation.watchdogTimeoutSeconds, 69)
    }

    func testFindSwipeInvocationUsesLongCommandDeadline() throws {
        let args = ForySwipeArgs(
            fromTarget: ForyTarget(label: "Bluetooth"),
            findTarget: ForyTarget(label: "Developer")
        )
        let payload = try ForyRegistry.create().serialize(args)
        let invocation = try CommandInvocation(name: .swipe, payload: payload, codec: Codec.Context())

        XCTAssertTrue(IOSUseProtocol.swipeFindsTarget(args))
        XCTAssertEqual(invocation.watchdogTimeoutSeconds, 60)
        XCTAssertEqual(IOSUseProtocol.swipeSocketReadTimeoutSeconds(args), 62)
    }

    func testPointAndDistanceSwipeInvocationsKeepDefaultCommandDeadline() throws {
        let pointArgs = ForySwipeArgs(toTarget: ForyTarget(point: ForyPoint(x: 20, y: 40)))
        let distanceArgs = ForySwipeArgs(
            distance: 200,
            dir: IOSUseProtocol.XCConstants.swipeDirectionForth
        )

        for args in [pointArgs, distanceArgs, ForySwipeArgs(toTarget: ForyTarget(label: "End"), fromTarget: ForyTarget(label: "Start"))] {
            let payload = try ForyRegistry.create().serialize(args)
            let invocation = try CommandInvocation(name: .swipe, payload: payload, codec: Codec.Context())

            XCTAssertFalse(IOSUseProtocol.swipeFindsTarget(args))
            XCTAssertEqual(invocation.watchdogTimeoutSeconds, 10)
            XCTAssertEqual(IOSUseProtocol.swipeSocketReadTimeoutSeconds(args), 12)
        }
    }

    func testDismissAlertByLabelInvocationKeepsExactLabel()
        throws
    {
        let args = ForyDismissAlertByLabelArgs(
            label: "Allow Full Access"
        )
        let payload = try ForyRegistry.create().serialize(args)
        let invocation = try CommandInvocation(
            name: .dismissAlertByLabel,
            payload: payload,
            codec: Codec.Context()
        )

        guard case .dismissAlertByLabel(let decoded) =
                invocation.arguments else {
            return XCTFail(
                "expected dismissAlertByLabel arguments"
            )
        }
        XCTAssertEqual(decoded.label, "Allow Full Access")
    }

    func testSecondConnectionIsAcceptedWhileFirstConnectionStaysOpen() throws {
        DriverServer.shared.stop()
        let port = try Self.freePort()
        try DriverServer.shared.start(port: port)

        var firstFD: Int32? = try Self.connect(port: port)
        defer {
            if let firstFD {
                Darwin.close(firstFD)
            }
        }
        let firstResponse = try Self.sendRequestAndReadResponse(fd: firstFD!, command: "unitUnknownFirst")
        XCTAssertFalse(firstResponse.ok)
        XCTAssertTrue(firstResponse.error.contains("unknown command"))

        let sem = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var secondResult: Result<ForyResponseFrame, Error>?
        DispatchQueue.global().async {
            do {
                let fd = try Self.connect(port: port)
                defer { Darwin.close(fd) }
                let response = try Self.sendRequestAndReadResponse(fd: fd, command: "unitUnknownSecond")
                lock.lock()
                secondResult = .success(response)
                lock.unlock()
            } catch {
                lock.lock()
                secondResult = .failure(error)
                lock.unlock()
            }
            sem.signal()
        }

        usleep(50_000)
        XCTAssertEqual(sem.wait(timeout: .now() + .seconds(2)), .success)
        lock.lock()
        let result = secondResult
        lock.unlock()
        switch result {
        case .success(let response):
            XCTAssertFalse(response.ok)
            XCTAssertTrue(response.error.contains("unknown command"))
        case .failure(let error):
            XCTFail("second client should be accepted while first remains open, got \(error)")
        case nil:
            XCTFail("second client did not report a result")
        }

        let thirdOnFirst = try Self.sendRequestAndReadResponse(fd: firstFD!, command: "unitUnknownFirstStillOpen")
        XCTAssertFalse(thirdOnFirst.ok)
        XCTAssertTrue(thirdOnFirst.error.contains("unknown command"))
    }

    func testSameConnectionHandlesMultipleRequestResponseCycles() throws {
        DriverServer.shared.stop()
        let port = try Self.freePort()
        try DriverServer.shared.start(port: port)

        let fd = try Self.connect(port: port)
        defer { Darwin.close(fd) }

        let first = try Self.sendRequestAndReadResponse(fd: fd, command: "unitUnknownFirst")
        let second = try Self.sendRequestAndReadResponse(fd: fd, command: "unitUnknownSecond")

        XCTAssertFalse(first.ok)
        XCTAssertTrue(first.error.contains("unknown command"))
        let firstPayload = try Self.errorPayload(first)
        XCTAssertEqual(firstPayload.category, IOSUseErrorCategory.protocolFailure)
        XCTAssertEqual(firstPayload.code, IOSUseErrorCode.unknownCommand)
        XCTAssertEqual(firstPayload.phase, IOSUseErrorPhase.validation)
        XCTAssertFalse(firstPayload.fatal)
        XCTAssertFalse(second.ok)
        XCTAssertTrue(second.error.contains("unknown command"))
    }

    func testPendingEmptyConnectionDoesNotBlockNextClient() throws {
        DriverServer.shared.stop()
        let port = try Self.freePort()
        try DriverServer.shared.start(port: port)

        let emptyFD = try Self.connect(port: port)
        defer { Darwin.close(emptyFD) }
        usleep(50_000)

        let commandFD = try Self.connect(port: port)
        defer { Darwin.close(commandFD) }
        let response = try Self.sendRequestAndReadResponse(fd: commandFD, command: "unitUnknownAfterPendingEmpty")

        XCTAssertFalse(response.ok)
        XCTAssertTrue(response.error.contains("unknown command"))

        let pendingResponse = try Self.sendRequestAndReadResponse(fd: emptyFD, command: "unitUnknownPendingStillOpen")
        XCTAssertFalse(pendingResponse.ok)
        XCTAssertTrue(pendingResponse.error.contains("unknown command"))
    }

    func testPartialInitialFrameDoesNotBlockNextClient() throws {
        DriverServer.shared.stop()
        let port = try Self.freePort()
        try DriverServer.shared.start(port: port)

        let firstFD = try Self.connect(port: port)
        defer { Darwin.close(firstFD) }

        let firstRequest = try Self.serializedRequest(command: "unitUnknownPartialFirst")
        try Self.writeAll(fd: firstFD, data: firstRequest.prefix(1))
        usleep(50_000)

        let sem = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var secondResult: Result<ForyResponseFrame, Error>?
        DispatchQueue.global().async {
            do {
                let fd = try Self.connect(port: port)
                defer { Darwin.close(fd) }
                let response = try Self.sendRequestAndReadResponse(fd: fd, command: "unitUnknownSecondAfterPartial")
                lock.lock()
                secondResult = .success(response)
                lock.unlock()
            } catch {
                lock.lock()
                secondResult = .failure(error)
                lock.unlock()
            }
            sem.signal()
        }

        XCTAssertEqual(sem.wait(timeout: .now() + .seconds(2)), .success)
        lock.lock()
        let result = secondResult
        lock.unlock()
        switch result {
        case .success(let response):
            XCTAssertFalse(response.ok)
            XCTAssertTrue(response.error.contains("unknown command"))
        case .failure(let error):
            XCTFail("second client should not be blocked by a partial first frame, got \(error)")
        case nil:
            XCTFail("second client did not report a result")
        }

        try Self.writeAll(fd: firstFD, data: firstRequest.dropFirst(1))
        let firstResponse = try Self.readResponse(fd: firstFD)
        XCTAssertFalse(firstResponse.ok)
        XCTAssertTrue(firstResponse.error.contains("unknown command"))
    }

    func testConcurrentKnownCommandsAreSerializedOnMainThreadInQueueOrder() throws {
        DriverServer.shared.stop()
        let port = try Self.freePort()

        let lock = NSLock()
        var activeCommands = 0
        var maxActiveCommands = 0
        var mainThreadExecutions = 0
        var startOrder: [String] = []
        let firstStarted = DispatchSemaphore(value: 0)

        DriverServer.dispatchForyForTesting = { command in
            XCTAssertTrue(Thread.isMainThread)
            lock.lock()
            activeCommands += 1
            maxActiveCommands = max(maxActiveCommands, activeCommands)
            mainThreadExecutions += 1
            startOrder.append(command.rawValue)
            lock.unlock()

            if command == .home {
                firstStarted.signal()
                usleep(100_000)
            }

            lock.lock()
            activeCommands -= 1
            lock.unlock()
            return Codec.foryOK()
        }
        defer { DriverServer.dispatchForyForTesting = nil }

        try DriverServer.shared.start(port: port)

        let done = expectation(description: "concurrent known commands complete")
        done.expectedFulfillmentCount = 2
        let resultLock = NSLock()
        var responses: [ForyResponseFrame] = []
        var errors: [Error] = []

        DispatchQueue.global().async {
            do {
                let fd = try Self.connect(port: port)
                defer { Darwin.close(fd) }
                let response = try Self.sendRequestAndReadResponse(fd: fd, command: Command.home.rawValue)
                resultLock.lock()
                responses.append(response)
                resultLock.unlock()
            } catch {
                resultLock.lock()
                errors.append(error)
                resultLock.unlock()
            }
            done.fulfill()
        }

        DispatchQueue.global().async {
            guard firstStarted.wait(timeout: .now() + .seconds(1)) == .success else {
                resultLock.lock()
                errors.append(NSError(domain: "ServerTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "first command did not start"]))
                resultLock.unlock()
                done.fulfill()
                return
            }
            do {
                let fd = try Self.connect(port: port)
                defer { Darwin.close(fd) }
                let response = try Self.sendRequestAndReadResponse(fd: fd, command: Command.screenshot.rawValue)
                resultLock.lock()
                responses.append(response)
                resultLock.unlock()
            } catch {
                resultLock.lock()
                errors.append(error)
                resultLock.unlock()
            }
            done.fulfill()
        }

        wait(for: [done], timeout: 2)

        resultLock.lock()
        let capturedResponses = responses
        let capturedErrors = errors
        resultLock.unlock()
        XCTAssertTrue(capturedErrors.isEmpty, "unexpected errors: \(capturedErrors)")
        XCTAssertEqual(capturedResponses.count, 2)
        XCTAssertTrue(capturedResponses.allSatisfy(\.ok))

        lock.lock()
        let capturedMaxActiveCommands = maxActiveCommands
        let capturedMainThreadExecutions = mainThreadExecutions
        let capturedStartOrder = startOrder
        lock.unlock()
        XCTAssertEqual(capturedMainThreadExecutions, 2)
        XCTAssertEqual(capturedMaxActiveCommands, 1)
        XCTAssertEqual(capturedStartOrder, [Command.home.rawValue, Command.screenshot.rawValue])
    }

    func testMediaImportDispatchesOnDedicatedBackgroundLane() throws {
        DriverServer.shared.stop()
        let port = try Self.freePort()
        let dispatched = expectation(description: "media import dispatched")

        DriverServer.dispatchForyForTesting = { command in
            XCTAssertEqual(command, .mediaImport)
            XCTAssertFalse(Thread.isMainThread)
            dispatched.fulfill()
            return Codec.foryOK()
        }
        defer { DriverServer.dispatchForyForTesting = nil }
        try DriverServer.shared.start(port: port)

        let fd = try Self.connect(port: port)
        defer { Darwin.close(fd) }
        let args = ForyMediaImportArgs(
            kind: "photo",
            originalFilename: "fixture.png",
            uniformTypeIdentifier: "public.png",
            byteCount: 3,
            data: Data([1, 2, 3])
        )
        let payload = try createFory().serialize(args)
        let response = try Self.sendRequestAndReadResponse(
            fd: fd,
            command: Command.mediaImport.rawValue,
            payload: payload
        )

        wait(for: [dispatched], timeout: 1)
        XCTAssertTrue(response.ok)
    }

    private static func freePort() throws -> UInt16 {
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw NSError(domain: "socket", code: Int(errno)) }
        defer { Darwin.close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let bindResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else { throw NSError(domain: "bind", code: Int(errno)) }
        var bound = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let nameResult = withUnsafeMutablePointer(to: &bound) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.getsockname(fd, $0, &length)
            }
        }
        guard nameResult == 0 else { throw NSError(domain: "getsockname", code: Int(errno)) }
        return UInt16(bigEndian: bound.sin_port)
    }

    private static func connect(port: UInt16) throws -> Int32 {
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw NSError(domain: "socket", code: Int(errno)) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard result == 0 else {
            let err = errno
            Darwin.close(fd)
            throw NSError(domain: "connect", code: Int(err))
        }
        return fd
    }

    private static func sendRequestAndReadResponse(
        fd: Int32,
        command: String,
        payload: Data = Data()
    ) throws -> ForyResponseFrame {
        try writeAll(fd: fd, data: try serializedRequest(command: command, payload: payload))
        return try readResponse(fd: fd)
    }

    private static func serializedRequest(command: String, payload: Data = Data()) throws -> Data {
        let fory = createFory()
        let request = ForyRequestFrame(command: command, payload: payload)
        let body = try fory.serialize(request)
        var frame = Data()
        var length = UInt32(body.count).bigEndian
        withUnsafeBytes(of: &length) { frame.append(contentsOf: $0) }
        frame.append(body)
        return frame
    }

    private static func readResponse(fd: Int32) throws -> ForyResponseFrame {
        let fory = createFory()
        return try fory.deserialize(readLengthPrefixedData(fd), as: ForyResponseFrame.self)
    }

    private static func errorPayload(_ response: ForyResponseFrame) throws -> ForyErrorPayload {
        try createFory().deserialize(response.payload, as: ForyErrorPayload.self)
    }

    private static func writeAll<T: DataProtocol>(fd: Int32, data: T) throws {
        let bytes = Array(data)
        var offset = 0
        while offset < bytes.count {
            let written = bytes.withUnsafeBytes { rawBuffer in
                Darwin.write(fd, rawBuffer.baseAddress!.advanced(by: offset), bytes.count - offset)
            }
            if written < 0 {
                if errno == EINTR { continue }
                throw NSError(domain: "write", code: Int(errno))
            }
            if written == 0 {
                throw NSError(domain: "write", code: 0)
            }
            offset += written
        }
    }

    private static func readLengthPrefixedData(_ fd: Int32) throws -> Data {
        var lengthBytes = [UInt8](repeating: 0, count: 4)
        try readExact(fd, into: &lengthBytes)
        let length = Int((UInt32(lengthBytes[0]) << 24) | (UInt32(lengthBytes[1]) << 16) | (UInt32(lengthBytes[2]) << 8) | UInt32(lengthBytes[3]))
        var data = [UInt8](repeating: 0, count: length)
        try readExact(fd, into: &data)
        return Data(data)
    }

    private static func readExact(_ fd: Int32, into buffer: inout [UInt8]) throws {
        var offset = 0
        while offset < buffer.count {
            let remaining = buffer.count - offset
            let n = buffer.withUnsafeMutableBytes { rawBuffer in
                Darwin.read(fd, rawBuffer.baseAddress!.advanced(by: offset), remaining)
            }
            if n <= 0 { throw NSError(domain: "read", code: Int(errno)) }
            offset += n
        }
    }
}
