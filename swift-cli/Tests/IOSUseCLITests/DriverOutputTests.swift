import XCTest
@testable import IOSUseCLI
import IOSUseProtocol

final class DriverOutputTests: XCTestCase {
    func testFormatDomRebuildsFlatPreorderTree() {
        let payload = ForyDomPayload(
            app: "com.apple.Preferences",
            windowSize: ForyPoint(x: 402, y: 874),
            elements: [
                ForyDomElement(traits: ["NavigationBar"], childCount: 2, rect: ForyRect(x: 0, y: 44, w: 402, h: 60)),
                ForyDomElement(traits: ["Button"], label: "Back", rect: ForyRect(x: 16, y: 54, w: 44, h: 44)),
                ForyDomElement(traits: ["Text"], label: "Settings", rect: ForyRect(x: 156, y: 54, w: 132, h: 44)),
                ForyDomElement(traits: ["Table"], childCount: 1, rect: ForyRect(x: 0, y: 100, w: 402, h: 774)),
                ForyDomElement(traits: ["Cell"], childCount: 1, label: "Wi-Fi", rect: ForyRect(x: 0, y: 100, w: 402, h: 44)),
                ForyDomElement(traits: ["Switch"], value: "1", rect: ForyRect(x: 340, y: 10, w: 50, h: 30)),
            ]
        )

        let output = DriverOutput.formatDom(payload)

        XCTAssertTrue(output.contains("App: com.apple.Preferences"))
        XCTAssertTrue(output.contains("Wi-Fi [Cell]"))
        XCTAssertTrue(output.contains("=1 [Switch]"))
    }

    func testPresentationDomElementsInfersHorizontalFromDirectChildren() {
        let elements = [
            ForyDomElement(traits: ["Collection"], childCount: 2),
            ForyDomElement(traits: ["Cell"], label: "A", rect: ForyRect(x: 10, y: 20, w: 80, h: 80)),
            ForyDomElement(traits: ["Cell"], label: "B", rect: ForyRect(x: 140, y: 20, w: 80, h: 80)),
        ]

        let presentation = DriverOutput.presentationDomElements(elements)

        XCTAssertEqual(presentation[0].traits, ["Collection", "horizontal"])
        XCTAssertEqual(elements[0].traits, ["Collection"])
    }

    func testPresentationDomElementsLeavesWebViewUntouched() {
        let elements = [
            ForyDomElement(traits: ["Web"], childCount: 1),
            ForyDomElement(traits: ["Text"], label: "Content", rect: ForyRect(x: 0, y: 100, w: 300, h: 40)),
        ]

        XCTAssertEqual(
            DriverOutput.presentationDomElements(elements)[0].traits,
            ["Web"]
        )
    }

    func testFormatGestureAndMachineOutput() {
        let pinch = ForyGesturePayload(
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
            hold: 0.07,
            steps: 25
        )
        let text = DriverOutput.formatGesture(pinch)
        XCTAssertTrue(text.contains("Gesture pinch"))
        XCTAssertTrue(text.contains("scale=2.00"))
        XCTAssertTrue(text.contains("spread=140.0->280.0"))
        XCTAssertTrue(text.contains("duration=400ms"))
        XCTAssertTrue(text.contains("hold=70ms"))

        let drag = ForyGesturePayload(
            kind: "drag",
            fingerCount: 1,
            fromPoint: ForyPoint(x: 100, y: 200),
            toPoint: ForyPoint(x: 220, y: 320),
            duration: 0.35,
            startHold: 0.5,
            hold: 0.07,
            steps: 22
        )
        XCTAssertTrue(DriverOutput.formatGesture(drag).contains("startHold=500ms"))

        let result = DriverCommandResult(stdout: text, payload: .gesture(pinch))
        let (machine, warnings) = result.machineOutput(for: .gesture(GestureOptions(kind: .pinch, scale: 2.0)))
        XCTAssertTrue(warnings.isEmpty)
        guard case .object(let dict) = machine else {
            return XCTFail("Expected JSON object")
        }
        XCTAssertEqual(dict["kind"], .string("pinch"))
        XCTAssertEqual(dict["fingerCount"], .integer(2))
        XCTAssertEqual(dict["scale"], .double(2.0))
        XCTAssertEqual(dict["endSpread"], .double(280.0))
        XCTAssertEqual(dict["steps"], .integer(25))
    }
}
