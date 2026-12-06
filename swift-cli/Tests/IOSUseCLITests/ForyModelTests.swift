import XCTest
import IOSUseProtocol

final class ForyModelTests: XCTestCase {
    func testForyRegistryCanSerializeRequestFrame() throws {
        let fory = ForyRegistry.create()
        let payload = try fory.serialize(ForyWaitForArgs(
            target: ForyTarget(label: "General", traits: "Cell", cindex: -1),
            timeout: 1.5,
            gone: true,
            matchMode: IOSUseWaitForMatchMode.regex.rawValue
        ))
        let frame = ForyRequestFrame(command: DriverCommand.waitFor.rawValue, payload: payload)
        let encoded = try fory.serialize(frame)
        let decoded = try fory.deserialize(encoded, as: ForyRequestFrame.self)

        XCTAssertEqual(decoded.command, "waitFor")
        let args = try fory.deserialize(decoded.payload, as: ForyWaitForArgs.self)
        XCTAssertEqual(args.target.label, "General")
        XCTAssertEqual(args.target.traits, "Cell")
        XCTAssertEqual(args.target.cindex, -1)
        XCTAssertEqual(args.timeout, 1.5)
        XCTAssertTrue(args.gone)
        XCTAssertEqual(args.matchMode, IOSUseWaitForMatchMode.regex.rawValue)
    }

    func testWaitAppForegroundModelsRoundTripBackendNeutralStateAndOptionalDom() throws {
        let fory = ForyRegistry.create()
        let args = ForyWaitAppForegroundArgs(
            acceptedBundleIds: ["com.example.app", "com.example.other"],
            timeout: 4.5,
            returnDom: true
        )
        let decodedArgs = try fory.deserialize(try fory.serialize(args), as: ForyWaitAppForegroundArgs.self)
        XCTAssertEqual(decodedArgs.expectedBundleId, "")
        XCTAssertEqual(decodedArgs.acceptedBundleIds, ["com.example.app", "com.example.other"])
        XCTAssertEqual(decodedArgs.timeout, 4.5)
        XCTAssertTrue(decodedArgs.returnDom)

        let payload = ForyWaitAppForegroundPayload(
            expectedBundleId: "com.example.app",
            activeBundleId: "com.apple.springboard",
            appState: IOSUseAppState.foreground.rawValue,
            snapshotReady: true,
            elapsed: 0.125,
            dom: ForyDomPayload(app: "com.apple.springboard")
        )
        let decodedPayload = try fory.deserialize(
            try fory.serialize(payload),
            as: ForyWaitAppForegroundPayload.self
        )
        XCTAssertEqual(decodedPayload.expectedBundleId, "com.example.app")
        XCTAssertEqual(decodedPayload.activeBundleId, "com.apple.springboard")
        XCTAssertEqual(decodedPayload.appState, IOSUseAppState.foreground.rawValue)
        XCTAssertTrue(decodedPayload.snapshotReady)
        XCTAssertEqual(decodedPayload.elapsed, 0.125)
        XCTAssertEqual(decodedPayload.dom?.app, "com.apple.springboard")
    }

    func testMediaImportModelsRoundTripBinaryPayloadAndReceipt() throws {
        let fory = ForyRegistry.create()
        let args = ForyMediaImportArgs(
            kind: "photo",
            originalFilename: "fixture.heic",
            uniformTypeIdentifier: "public.heic",
            byteCount: 4,
            data: Data([0, 1, 2, 3])
        )
        let decodedArgs = try fory.deserialize(
            try fory.serialize(args),
            as: ForyMediaImportArgs.self
        )
        XCTAssertEqual(decodedArgs.kind, "photo")
        XCTAssertEqual(decodedArgs.originalFilename, "fixture.heic")
        XCTAssertEqual(decodedArgs.uniformTypeIdentifier, "public.heic")
        XCTAssertEqual(decodedArgs.byteCount, 4)
        XCTAssertEqual(decodedArgs.data, Data([0, 1, 2, 3]))

        let payload = ForyMediaImportPayload(
            kind: "photo",
            originalFilename: "fixture.heic",
            byteCount: 4,
            assetLocalIdentifier: "asset/1",
            permissionPromptHandled: true
        )
        let decodedPayload = try fory.deserialize(
            try fory.serialize(payload),
            as: ForyMediaImportPayload.self
        )
        XCTAssertEqual(decodedPayload.assetLocalIdentifier, "asset/1")
        XCTAssertTrue(decodedPayload.permissionPromptHandled)
    }

    func testGuardedAlertModelsRoundTripSelectionCandidatesAndErrorContext() throws {
        let fory = ForyRegistry.create()
        let args = ForyDismissAlertArgs(
            selection: IOSUseAlertSelectionMode.visualPrimary.rawValue,
            scope: IOSUseAlertScope.springboard.rawValue,
            wait: 3
        )
        let decodedArgs = try fory.deserialize(
            try fory.serialize(args),
            as: ForyDismissAlertArgs.self
        )
        XCTAssertEqual(decodedArgs.selection, IOSUseAlertSelectionMode.visualPrimary.rawValue)
        XCTAssertEqual(decodedArgs.scope, IOSUseAlertScope.springboard.rawValue)
        XCTAssertEqual(decodedArgs.wait, 3)

        let alert = ForyAlertPayload(
            dismissed: false,
            surface: "springboard",
            kind: "alert",
            text: "Runner request",
            buttonCount: 2,
            buttons: [
                ForyAlertButton(
                    queryIndex: 1,
                    label: "Allow",
                    identifier: "allow",
                    hittable: true,
                    frame: ForyRect(x: 100, y: 200, w: 80, h: 44)
                ),
            ],
            requestedSelection: "visualPrimary",
            selectionStrategy: "visualPrimaryHeuristic",
            selectedIndex: 1,
            button: "Allow",
            layoutDirection: "leftToRight",
            layoutDirectionSource: "runnerEffective",
            reason: "fixture"
        )
        let error = ForyErrorPayload(
            category: IOSUseErrorCategory.lookup,
            code: IOSUseErrorCode.alertAmbiguous,
            phase: IOSUseErrorPhase.lookup,
            alert: alert
        )
        let decodedError = try fory.deserialize(
            try fory.serialize(error),
            as: ForyErrorPayload.self
        )

        XCTAssertEqual(decodedError.alert?.surface, "springboard")
        XCTAssertEqual(decodedError.alert?.buttonCount, 2)
        XCTAssertEqual(decodedError.alert?.buttons.first?.queryIndex, 1)
        XCTAssertEqual(decodedError.alert?.buttons.first?.frame?.w, 80)
        XCTAssertEqual(decodedError.alert?.layoutDirectionSource, "runnerEffective")
    }

    func testGestureModelsRoundTripWithoutBreakingLegacySwipe() throws {
        let fory = ForyRegistry.create()
        XCTAssertTrue(DriverCommand.gesture.metadata.mutatesUI)

        let args = ForyGestureArgs(
            kind: IOSUseGestureKind.rotate.rawValue,
            center: ForyTarget(label: "Canvas", traits: "Image", cindex: 0),
            fromTarget: ForyTarget(point: ForyPoint(x: 100, y: 200)),
            toTarget: ForyTarget(point: ForyPoint(x: 240, y: 310)),
            scale: 1.75,
            spread: 140,
            angle: -45,
            hasAngle: true,
            radius: 100,
            duration: 0.45,
            startHold: 0.5,
            hold: 0.0,
            steps: 28
        )
        let frame = ForyRequestFrame(
            command: GestureCommand.command.rawValue,
            payload: try fory.serialize(args)
        )
        let decodedFrame = try fory.deserialize(try fory.serialize(frame), as: ForyRequestFrame.self)
        XCTAssertEqual(decodedFrame.command, "gesture")
        let decodedArgs = try fory.deserialize(decodedFrame.payload, as: ForyGestureArgs.self)
        XCTAssertEqual(decodedArgs.kind, "rotate")
        XCTAssertEqual(decodedArgs.center.label, "Canvas")
        XCTAssertEqual(decodedArgs.center.traits, "Image")
        XCTAssertEqual(decodedArgs.center.cindex, 0)
        XCTAssertEqual(decodedArgs.angle, -45)
        XCTAssertTrue(decodedArgs.hasAngle)
        XCTAssertEqual(decodedArgs.radius, 100)
        XCTAssertEqual(decodedArgs.startHold, 0.5)
        XCTAssertEqual(decodedArgs.hold, 0.0)
        XCTAssertEqual(decodedArgs.steps, 28)

        let payload = ForyGesturePayload(
            kind: "pinch",
            fingerCount: 2,
            center: ForyPoint(x: 201, y: 437),
            startPoints: [ForyPoint(x: 151.5, y: 387.5), ForyPoint(x: 250.5, y: 486.5)],
            endPoints: [ForyPoint(x: 102, y: 338), ForyPoint(x: 300, y: 536)],
            scale: 2.0,
            spread: 140,
            endSpread: 280,
            angle: 45,
            duration: 0.4,
            startHold: 0,
            hold: 0.07,
            steps: 25
        )
        let decodedPayload = try fory.deserialize(try fory.serialize(payload), as: ForyGesturePayload.self)
        XCTAssertEqual(decodedPayload.kind, "pinch")
        XCTAssertEqual(decodedPayload.fingerCount, 2)
        XCTAssertEqual(decodedPayload.startPoints.count, 2)
        XCTAssertEqual(decodedPayload.endPoints.count, 2)
        XCTAssertEqual(decodedPayload.endSpread, 280)

        // Legacy ForySwipeArgs still round-trips untouched
        let swipeArgs = ForySwipeArgs(
            toTarget: ForyTarget(point: ForyPoint(x: 200, y: 300)),
            fromTarget: ForyTarget(point: ForyPoint(x: 200, y: 600)),
            distance: 300,
            dir: IOSUseSwipeDirection.down.rawValue
        )
        let decodedSwipe = try fory.deserialize(try fory.serialize(swipeArgs), as: ForySwipeArgs.self)
        XCTAssertEqual(decodedSwipe.distance, 300)
        XCTAssertEqual(decodedSwipe.dir, IOSUseSwipeDirection.down.rawValue)
    }
}
