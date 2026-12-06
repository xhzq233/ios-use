import Foundation
import Fory

@ForyStruct
public struct ForyRect {
    public var x: Int32 = 0
    public var y: Int32 = 0
    public var w: Int32 = 0
    public var h: Int32 = 0

    public init(x: Int32 = 0, y: Int32 = 0, w: Int32 = 0, h: Int32 = 0) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }
}

@ForyStruct
public struct ForyPoint {
    public var x: Double = 0
    public var y: Double = 0

    public init(x: Double = 0, y: Double = 0) {
        self.x = x
        self.y = y
    }
}

@ForyStruct
public struct ForyTarget {
    public var label: String = ""
    public var point: ForyPoint? = nil
    public var traits: String = ""
    public var cindex: Int32? = nil

    public init(label: String = "", point: ForyPoint? = nil, traits: String = "", cindex: Int32? = nil) {
        self.label = label
        self.point = point
        self.traits = traits
        self.cindex = cindex
    }
}

@ForyStruct
public struct ForyRequestFrame {
    public var command: String = ""
    public var payload: Data = Data()

    public init(command: String = "", payload: Data = Data()) {
        self.command = command
        self.payload = payload
    }
}

@ForyStruct
public struct ForyResponseFrame {
    public var ok: Bool = false
    public var error: String = ""
    public var payload: Data = Data()

    public init(ok: Bool = false, error: String = "", payload: Data = Data()) {
        self.ok = ok
        self.error = error
        self.payload = payload
    }
}

@ForyStruct
public struct ForyEmptyPayload {
    public init() {}
}

@ForyStruct
public struct ForyFindMatch {
    public var elemType: Int32 = 0
    public var label: String = ""
    public var rect: ForyRect? = nil
    public var traits: [String] = []
    public var value: String = ""
    public var ancestors: [String] = []

    public init(elemType: Int32 = 0, label: String = "", rect: ForyRect? = nil, traits: [String] = [], value: String = "", ancestors: [String] = []) {
        self.elemType = elemType
        self.label = label
        self.rect = rect
        self.traits = traits
        self.value = value
        self.ancestors = ancestors
    }
}

@ForyStruct
public struct ForyErrorCandidate {
    public var element: ForyFindMatch = ForyFindMatch()
    public var rejectedBy: [String] = []

    public init(element: ForyFindMatch = ForyFindMatch(), rejectedBy: [String] = []) {
        self.element = element
        self.rejectedBy = rejectedBy
    }
}

@ForyStruct
public struct ForyAlertButton {
    public var queryIndex: Int32 = -1
    public var label: String = ""
    public var identifier: String = ""
    public var hittable: Bool = false
    public var frame: ForyRect? = nil

    public init(
        queryIndex: Int32 = -1,
        label: String = "",
        identifier: String = "",
        hittable: Bool = false,
        frame: ForyRect? = nil
    ) {
        self.queryIndex = queryIndex
        self.label = label
        self.identifier = identifier
        self.hittable = hittable
        self.frame = frame
    }
}

@ForyStruct
public struct ForyAlertPayload {
    public var dismissed: Bool = false
    public var surface: String = ""
    public var kind: String = ""
    public var text: String = ""
    public var buttonCount: Int32 = 0
    public var buttons: [ForyAlertButton] = []
    public var requestedSelection: String = ""
    public var selectionStrategy: String = ""
    public var selectedIndex: Int32 = -1
    public var button: String = ""
    public var layoutDirection: String = ""
    public var layoutDirectionSource: String = ""
    public var reason: String = ""

    public init(
        dismissed: Bool = false,
        surface: String = "",
        kind: String = "",
        text: String = "",
        buttonCount: Int32 = 0,
        buttons: [ForyAlertButton] = [],
        requestedSelection: String = "",
        selectionStrategy: String = "",
        selectedIndex: Int32 = -1,
        button: String = "",
        layoutDirection: String = "",
        layoutDirectionSource: String = "",
        reason: String = ""
    ) {
        self.dismissed = dismissed
        self.surface = surface
        self.kind = kind
        self.text = text
        self.buttonCount = buttonCount
        self.buttons = buttons
        self.requestedSelection = requestedSelection
        self.selectionStrategy = selectionStrategy
        self.selectedIndex = selectedIndex
        self.button = button
        self.layoutDirection = layoutDirection
        self.layoutDirectionSource = layoutDirectionSource
        self.reason = reason
    }
}

@ForyStruct
public struct ForyErrorPayload {
    public var category: String = ""
    public var code: String = ""
    public var phase: String = ""
    public var retryable: Bool = false
    public var fatal: Bool = false
    public var target: ForyTarget? = nil
    public var candidateCount: Int32 = 0
    public var suggestions: [String] = []
    public var candidates: [ForyErrorCandidate] = []
    public var alert: ForyAlertPayload? = nil

    public init(
        category: String = "",
        code: String = "",
        phase: String = "",
        retryable: Bool = false,
        fatal: Bool = false,
        target: ForyTarget? = nil,
        candidateCount: Int32 = 0,
        suggestions: [String] = [],
        candidates: [ForyErrorCandidate] = [],
        alert: ForyAlertPayload? = nil
    ) {
        self.category = category
        self.code = code
        self.phase = phase
        self.retryable = retryable
        self.fatal = fatal
        self.target = target
        self.candidateCount = candidateCount
        self.suggestions = suggestions
        self.candidates = candidates
        self.alert = alert
    }
}

@ForyStruct
public struct ForyElementState {
    public var enabled: Bool = false
    public var visible: Bool = false
    public var selected: Bool = false
    public var focused: Bool = false
    public var opaque: Bool = false

    public init(
        enabled: Bool = false,
        visible: Bool = false,
        selected: Bool = false,
        focused: Bool = false,
        opaque: Bool = false
    ) {
        self.enabled = enabled
        self.visible = visible
        self.selected = selected
        self.focused = focused
        self.opaque = opaque
    }
}

@ForyStruct
public struct ForyElementHierarchy {
    public var parentID: String = ""
    public var depth: Int32 = 0
    public var index: Int32 = 0
    public var path: [String] = []

    public init(
        parentID: String = "",
        depth: Int32 = 0,
        index: Int32 = 0,
        path: [String] = []
    ) {
        self.parentID = parentID
        self.depth = depth
        self.index = index
        self.path = path
    }
}

@ForyStruct
public struct ForyDomElement {
    public var nodeID: String = ""
    public var type: String = ""
    public var elementType: Int32 = 0
    public var traits: [String] = []
    public var childCount: Int32 = 0
    public var label: String = ""
    public var accessibilityLabel: String = ""
    public var labelSource: String = ""
    public var value: String = ""
    public var identifier: String = ""
    public var hint: String = ""
    public var className: String = ""
    public var state: ForyElementState = ForyElementState()
    public var hierarchy: ForyElementHierarchy = ForyElementHierarchy()
    public var ancestors: [String] = []
    public var zOrder: Int32 = 0
    public var snapshotGeneration: Int64 = 0
    public var rect: ForyRect? = nil

    public init(
        nodeID: String = "",
        type: String = "",
        elementType: Int32 = 0,
        traits: [String] = [],
        childCount: Int32 = 0,
        label: String = "",
        accessibilityLabel: String = "",
        labelSource: String = "",
        value: String = "",
        identifier: String = "",
        hint: String = "",
        className: String = "",
        state: ForyElementState = ForyElementState(),
        hierarchy: ForyElementHierarchy = ForyElementHierarchy(),
        ancestors: [String] = [],
        zOrder: Int32 = 0,
        snapshotGeneration: Int64 = 0,
        rect: ForyRect? = nil
    ) {
        self.nodeID = nodeID
        self.type = type
        self.elementType = elementType
        self.traits = traits
        self.childCount = childCount
        self.label = label
        self.accessibilityLabel = accessibilityLabel
        self.labelSource = labelSource
        self.value = value
        self.identifier = identifier
        self.hint = hint
        self.className = className
        self.state = state
        self.hierarchy = hierarchy
        self.ancestors = ancestors
        self.zOrder = zOrder
        self.snapshotGeneration = snapshotGeneration
        self.rect = rect
    }
}

@ForyStruct
public struct ForyDomPayload {
    public var app: String = ""
    public var observation: String = ""
    public var windowSize: ForyPoint = ForyPoint()
    public var raw: String = ""
    public var snapshotGeneration: Int64 = 0
    public var elements: [ForyDomElement] = []

    public init(
        app: String = "",
        observation: String = "",
        windowSize: ForyPoint = ForyPoint(),
        raw: String = "",
        snapshotGeneration: Int64 = 0,
        elements: [ForyDomElement] = []
    ) {
        self.app = app
        self.observation = observation
        self.windowSize = windowSize
        self.raw = raw
        self.snapshotGeneration = snapshotGeneration
        self.elements = elements
    }
}

@ForyStruct
public struct ForyScreenshotPayload {
    public var jpeg: Data = Data()
    /// The current screen coordinate space in logical points, when the driver
    /// can report it reliably. A zero value asks the host to resolve geometry.
    public var logicalSize: ForyPoint = ForyPoint()
    /// The UIKit screen scale used for the screenshot coordinate space.
    public var scale: Double = 0

    public init(jpeg: Data = Data(), logicalSize: ForyPoint = ForyPoint(), scale: Double = 0) {
        self.jpeg = jpeg
        self.logicalSize = logicalSize
        self.scale = scale
    }
}

@ForyStruct
public struct ForyElementSummary {
    public var nodeID: String = ""
    public var type: String = ""
    public var elemType: Int32 = 0
    public var label: String = ""
    public var value: String = ""
    public var identifier: String = ""
    public var hint: String = ""
    public var className: String = ""
    public var traits: [String] = []
    public var state: ForyElementState = ForyElementState()
    public var rect: ForyRect? = nil
    public var hierarchy: ForyElementHierarchy = ForyElementHierarchy()
    public var ancestors: [String] = []
    public var zOrder: Int32 = 0
    public var snapshotGeneration: Int64 = 0

    public init(
        nodeID: String = "",
        type: String = "",
        elemType: Int32 = 0,
        label: String = "",
        value: String = "",
        identifier: String = "",
        hint: String = "",
        className: String = "",
        traits: [String] = [],
        state: ForyElementState = ForyElementState(),
        rect: ForyRect? = nil,
        hierarchy: ForyElementHierarchy = ForyElementHierarchy(),
        ancestors: [String] = [],
        zOrder: Int32 = 0,
        snapshotGeneration: Int64 = 0
    ) {
        self.nodeID = nodeID
        self.type = type
        self.elemType = elemType
        self.label = label
        self.value = value
        self.identifier = identifier
        self.hint = hint
        self.className = className
        self.traits = traits
        self.state = state
        self.rect = rect
        self.hierarchy = hierarchy
        self.ancestors = ancestors
        self.zOrder = zOrder
        self.snapshotGeneration = snapshotGeneration
    }
}

@ForyStruct
public struct ForyWaitForPayload {
    public var element: ForyElementSummary = ForyElementSummary()
    public var waited: Double = 0
    public var snapshotGeneration: Int64 = 0

    public init(
        element: ForyElementSummary = ForyElementSummary(),
        waited: Double = 0,
        snapshotGeneration: Int64 = 0
    ) {
        self.element = element
        self.waited = waited
        self.snapshotGeneration = snapshotGeneration
    }

    public init(elemType: Int32 = 0, label: String = "", rect: ForyRect? = nil, waited: Double = 0) {
        self.element = ForyElementSummary(elemType: elemType, label: label, rect: rect)
        self.waited = waited
    }
}

@ForyStruct
public struct ForyHitView {
    public var className: String = ""
    public var rect: ForyRect? = nil
    public var accessibilityIdentifier: String = ""
    public var label: String = ""

    public init(
        className: String = "",
        rect: ForyRect? = nil,
        accessibilityIdentifier: String = "",
        label: String = ""
    ) {
        self.className = className
        self.rect = rect
        self.accessibilityIdentifier = accessibilityIdentifier
        self.label = label
    }
}

@ForyStruct
public struct ForyTouchFinalState {
    public var point: ForyPoint = ForyPoint()
    public var touchID: Int64 = 0
    public var phase: String = ""
    public var firstResponderClass: String = ""

    public init(
        point: ForyPoint = ForyPoint(),
        touchID: Int64 = 0,
        phase: String = "",
        firstResponderClass: String = ""
    ) {
        self.point = point
        self.touchID = touchID
        self.phase = phase
        self.firstResponderClass = firstResponderClass
    }
}

@ForyStruct
public struct ForyPixelPostcondition {
    public var beforeHash: String = ""
    public var afterHash: String = ""
    public var beforeCaptureGeneration: Int64 = 0
    public var afterCaptureGeneration: Int64 = 0
    public var logicalX: Double = 0
    public var logicalY: Double = 0
    public var logicalWidth: Double = 0
    public var logicalHeight: Double = 0
    public var changed: Bool = false

    public init(
        beforeHash: String = "",
        afterHash: String = "",
        beforeCaptureGeneration: Int64 = 0,
        afterCaptureGeneration: Int64 = 0,
        logicalX: Double = 0,
        logicalY: Double = 0,
        logicalWidth: Double = 0,
        logicalHeight: Double = 0,
        changed: Bool = false
    ) {
        self.beforeHash = beforeHash
        self.afterHash = afterHash
        self.beforeCaptureGeneration =
            beforeCaptureGeneration
        self.afterCaptureGeneration =
            afterCaptureGeneration
        self.logicalX = logicalX
        self.logicalY = logicalY
        self.logicalWidth = logicalWidth
        self.logicalHeight = logicalHeight
        self.changed = changed
    }
}

@ForyStruct
public struct ForyActionPostcondition {
    public var snapshotGeneration: Int64 = 0
    public var element: ForyElementSummary? = nil
    public var changed: Bool = false
    public var domChanged: Bool = false
    public var pixelEvidence: ForyPixelPostcondition? = nil

    public init(
        snapshotGeneration: Int64 = 0,
        element: ForyElementSummary? = nil,
        changed: Bool = false,
        domChanged: Bool = false,
        pixelEvidence: ForyPixelPostcondition? = nil
    ) {
        self.snapshotGeneration = snapshotGeneration
        self.element = element
        self.changed = changed
        self.domChanged = domChanged
        self.pixelEvidence = pixelEvidence
    }
}

@ForyStruct
public struct ForyElementPayload {
    public var element: ForyElementSummary = ForyElementSummary()
    public var hitView: ForyHitView? = nil
    public var finalState: ForyTouchFinalState? = nil
    public var postcondition: ForyActionPostcondition? = nil

    public init(
        element: ForyElementSummary,
        hitView: ForyHitView? = nil,
        finalState: ForyTouchFinalState? = nil,
        postcondition: ForyActionPostcondition? = nil
    ) {
        self.element = element
        self.hitView = hitView
        self.finalState = finalState
        self.postcondition = postcondition
    }

    public init(elemType: Int32 = 0, label: String = "", rect: ForyRect? = nil, ancestors: [String] = []) {
        self.element = ForyElementSummary(elemType: elemType, label: label, rect: rect, ancestors: ancestors)
    }
}

@ForyStruct
public struct ForySwipePayload {
    public var element: ForyElementSummary = ForyElementSummary()
    public var hitView: ForyHitView? = nil
    public var finalState: ForyTouchFinalState? = nil
    public var postcondition: ForyActionPostcondition? = nil
    public var scrolls: Int32 = 0
    public var scrollDirection: String = ""

    public init(
        element: ForyElementSummary,
        hitView: ForyHitView? = nil,
        finalState: ForyTouchFinalState? = nil,
        postcondition: ForyActionPostcondition? = nil,
        scrolls: Int32 = 0,
        scrollDirection: String = ""
    ) {
        self.element = element
        self.hitView = hitView
        self.finalState = finalState
        self.postcondition = postcondition
        self.scrolls = scrolls
        self.scrollDirection = scrollDirection
    }

    public init(ancestors: [String] = [], elemType: Int32 = 0, label: String = "", rect: ForyRect? = nil, scrolls: Int32 = 0, scrollDirection: String = "") {
        self.element = ForyElementSummary(elemType: elemType, label: label, rect: rect, ancestors: ancestors)
        self.scrolls = scrolls
        self.scrollDirection = scrollDirection
    }
}

@ForyStruct
public struct ForySimpleStringPayload {
    public var value: String = ""

    public init(value: String = "") {
        self.value = value
    }
}

@ForyStruct
public struct ForyProxyPayload {
    public var status: String = ""

    public init(status: String = "") {
        self.status = status
    }
}

@ForyStruct
public struct ForyRotatePayload {
    public var requestedOrientation: String = ""
    public var actualOrientation: String = ""

    public init(requestedOrientation: String = "", actualOrientation: String = "") {
        self.requestedOrientation = requestedOrientation
        self.actualOrientation = actualOrientation
    }
}

@ForyStruct
public struct ForyActivateAppArgs {
    public var bundleId: String = ""

    public init(bundleId: String = "") {
        self.bundleId = bundleId
    }
}

@ForyStruct
public struct ForyTerminateAppArgs {
    public var bundleId: String = ""

    public init(bundleId: String = "") {
        self.bundleId = bundleId
    }
}

@ForyStruct
public struct ForyRotateArgs {
    public var orientation: String = ""

    public init(orientation: String = "") {
        self.orientation = orientation
    }
}

@ForyStruct
public struct ForyDomArgs {
    public var raw: Bool = false
    public var waitQuiescence: Bool = false
    public var semantic: Bool = false
    public var diff: Bool = false
    public var since: String = ""

    public init(raw: Bool = false, waitQuiescence: Bool = false, semantic: Bool = false, diff: Bool = false, since: String = "") {
        self.semantic = semantic
        self.diff = diff
        self.since = since
        self.raw = raw
        self.waitQuiescence = waitQuiescence
    }
}

@ForyStruct
public struct ForyWaitForArgs {
    public var target: ForyTarget = ForyTarget()
    public var timeout: Double = 0
    public var gone: Bool = false
    public var matchMode: Int32 = IOSUseWaitForMatchMode.standard.rawValue

    public init(
        target: ForyTarget = ForyTarget(),
        timeout: Double = 0,
        gone: Bool = false,
        matchMode: Int32 = IOSUseWaitForMatchMode.standard.rawValue
    ) {
        self.target = target
        self.timeout = timeout
        self.gone = gone
        self.matchMode = matchMode
    }
}

@ForyStruct
public struct ForyInputArgs {
    public var target: ForyTarget = ForyTarget()
    public var content: String = ""
    public var deleteCount: Int32 = 0
    public var enter: Bool = false

    public init(
        target: ForyTarget = ForyTarget(),
        content: String = "",
        deleteCount: Int32 = 0,
        enter: Bool = false
    ) {
        self.target = target
        self.content = content
        self.deleteCount = deleteCount
        self.enter = enter
    }
}

@ForyStruct
public struct ForyTapArgs {
    public var target: ForyTarget = ForyTarget()
    public var offset: ForyPoint? = nil
    public var ratio: ForyPoint = ForyPoint(x: IOSUseProtocol.defaultTargetRatio, y: IOSUseProtocol.defaultTargetRatio)

    public init(target: ForyTarget = ForyTarget(), offset: ForyPoint? = nil, ratio: ForyPoint = ForyPoint(x: IOSUseProtocol.defaultTargetRatio, y: IOSUseProtocol.defaultTargetRatio)) {
        self.target = target
        self.offset = offset
        self.ratio = ratio
    }
}

@ForyStruct
public struct ForyLongPressArgs {
    public var target: ForyTarget = ForyTarget()
    public var duration: Double = 0

    public init(target: ForyTarget = ForyTarget(), duration: Double = 0) {
        self.target = target
        self.duration = duration
    }
}

@ForyStruct
public struct ForySwipeArgs {
    public var toTarget: ForyTarget = ForyTarget()
    public var fromTarget: ForyTarget = ForyTarget()
    public var findTarget: ForyTarget = ForyTarget()
    public var distance: Double = 0
    public var dir: Int32 = IOSUseProtocol.XCConstants.swipeDirectionUnspecified

    public init(toTarget: ForyTarget = ForyTarget(), fromTarget: ForyTarget = ForyTarget(), findTarget: ForyTarget = ForyTarget(), distance: Double = 0, dir: Int32 = IOSUseProtocol.XCConstants.swipeDirectionUnspecified) {
        self.toTarget = toTarget
        self.findTarget = findTarget
        self.fromTarget = fromTarget
        self.distance = distance
        self.dir = dir
    }
}

@ForyStruct
public struct ForyDismissAlertArgs {
    public var selection: Int32 = IOSUseAlertSelectionMode.onlyButton.rawValue
    public var index: Int32 = -1
    public var label: String = ""
    public var scope: Int32 = IOSUseAlertScope.any.rawValue
    public var wait: Double = 0

    public init(
        selection: Int32 = IOSUseAlertSelectionMode.onlyButton.rawValue,
        index: Int32 = -1,
        label: String = "",
        scope: Int32 = IOSUseAlertScope.any.rawValue,
        wait: Double = 0
    ) {
        self.selection = selection
        self.index = index
        self.label = label
        self.scope = scope
        self.wait = wait
    }
}

@ForyStruct
public struct ForyDismissAlertByLabelArgs {
    public var label: String = ""

    public init(label: String = "") {
        self.label = label
    }
}

@ForyStruct
public struct ForyProxyCAPushArgs {
    public var caBase64: String = ""

    public init(caBase64: String = "") {
        self.caBase64 = caBase64
    }
}

@ForyStruct
public struct ForyWaitAppForegroundArgs {
    /// Empty means the currently foreground interactive application.
    public var expectedBundleId: String = ""
    /// When expectedBundleId is empty, wait for any foreground app in this set.
    /// An empty set preserves the "any foreground app" behavior.
    public var acceptedBundleIds: [String] = []
    /// Zero selects IOSUseProtocol.appForegroundTimeoutSeconds.
    public var timeout: Double = 0
    /// Include the successful readiness snapshot in the response.
    public var returnDom: Bool = false
    /// Wait for a snapshot even without returning it (used by URL readiness).
    /// False with returnDom=false confirms foreground without reading the UI tree.
    public var waitForSnapshot: Bool = true

    public init(
        expectedBundleId: String = "",
        acceptedBundleIds: [String] = [],
        timeout: Double = 0,
        returnDom: Bool = false,
        waitForSnapshot: Bool = true
    ) {
        self.expectedBundleId = expectedBundleId
        self.acceptedBundleIds = acceptedBundleIds
        self.timeout = timeout
        self.returnDom = returnDom
        self.waitForSnapshot = waitForSnapshot
    }
}

@ForyStruct
public struct ForyWaitAppForegroundPayload {
    public var expectedBundleId: String = ""
    public var activeBundleId: String = ""
    public var appState: Int32 = IOSUseAppState.unknown.rawValue
    public var snapshotReady: Bool = false
    public var elapsed: Double = 0
    public var dom: ForyDomPayload? = nil

    public init(
        expectedBundleId: String = "",
        activeBundleId: String = "",
        appState: Int32 = IOSUseAppState.unknown.rawValue,
        snapshotReady: Bool = false,
        elapsed: Double = 0,
        dom: ForyDomPayload? = nil
    ) {
        self.expectedBundleId = expectedBundleId
        self.activeBundleId = activeBundleId
        self.appState = appState
        self.snapshotReady = snapshotReady
        self.elapsed = elapsed
        self.dom = dom
    }
}

@ForyStruct
public struct ForyMediaImportArgs {
    /// `photo` or `video`.
    public var kind: String = ""
    public var originalFilename: String = ""
    public var uniformTypeIdentifier: String = ""
    public var byteCount: Int64 = 0
    public var data: Data = Data()

    public init(
        kind: String = "",
        originalFilename: String = "",
        uniformTypeIdentifier: String = "",
        byteCount: Int64 = 0,
        data: Data = Data()
    ) {
        self.kind = kind
        self.originalFilename = originalFilename
        self.uniformTypeIdentifier = uniformTypeIdentifier
        self.byteCount = byteCount
        self.data = data
    }
}

@ForyStruct
public struct ForyMediaImportPayload {
    public var kind: String = ""
    public var originalFilename: String = ""
    public var byteCount: Int64 = 0
    public var assetLocalIdentifier: String = ""
    public var permissionPromptHandled: Bool = false

    public init(
        kind: String = "",
        originalFilename: String = "",
        byteCount: Int64 = 0,
        assetLocalIdentifier: String = "",
        permissionPromptHandled: Bool = false
    ) {
        self.kind = kind
        self.originalFilename = originalFilename
        self.byteCount = byteCount
        self.assetLocalIdentifier = assetLocalIdentifier
        self.permissionPromptHandled = permissionPromptHandled
    }
}

@ForyStruct
public struct ForyGestureArgs {
    /// "pinch", "pan", "rotate", or "drag".
    public var kind: String = ""
    /// Center target for pinch/rotate (point, label, or empty for appFrame center).
    public var center: ForyTarget = ForyTarget()
    /// Start target for pan/drag (point or label).
    public var fromTarget: ForyTarget = ForyTarget()
    /// End target for pan/drag (point or label).
    public var toTarget: ForyTarget = ForyTarget()
    /// Scale factor for pinch (> 0, != 1).
    public var scale: Double = 0
    /// Starting finger spacing in points for pinch/pan (<= 0 uses default).
    public var spread: Double = 0
    /// Angle in degrees: pinch axis angle or signed rotation angle for rotate.
    public var angle: Double = 0
    /// True when `angle` was explicitly supplied (distinguishes 0 deg from omitted pinch default).
    public var hasAngle: Bool = false
    /// Finger radius from center in points for rotate (<= 0 uses default).
    public var radius: Double = 0
    /// Movement duration in seconds (<= 0 uses default).
    public var duration: Double = 0
    /// Pre-move press-and-hold duration in seconds for drag (>= 0).
    public var startHold: Double = 0
    /// Pre-lift hold duration in seconds (>= 0; < 0 selects default hold).
    public var hold: Double = -1
    /// Step count (<= 0 computes default from duration / angle).
    public var steps: Int32 = 0

    public init(
        kind: String = "",
        center: ForyTarget = ForyTarget(),
        fromTarget: ForyTarget = ForyTarget(),
        toTarget: ForyTarget = ForyTarget(),
        scale: Double = 0,
        spread: Double = 0,
        angle: Double = 0,
        hasAngle: Bool = false,
        radius: Double = 0,
        duration: Double = 0,
        startHold: Double = 0,
        hold: Double = -1,
        steps: Int32 = 0
    ) {
        self.kind = kind
        self.center = center
        self.fromTarget = fromTarget
        self.toTarget = toTarget
        self.scale = scale
        self.spread = spread
        self.angle = angle
        self.hasAngle = hasAngle
        self.radius = radius
        self.duration = duration
        self.startHold = startHold
        self.hold = hold
        self.steps = steps
    }
}

@ForyStruct
public struct ForyGesturePayload {
    public var kind: String = ""
    public var fingerCount: Int32 = 0
    public var center: ForyPoint? = nil
    public var fromPoint: ForyPoint? = nil
    public var toPoint: ForyPoint? = nil
    public var startPoints: [ForyPoint] = []
    public var endPoints: [ForyPoint] = []
    public var scale: Double = 0
    public var spread: Double = 0
    public var endSpread: Double = 0
    public var angle: Double = 0
    public var radius: Double = 0
    public var duration: Double = 0
    public var startHold: Double = 0
    public var hold: Double = 0
    public var steps: Int32 = 0
    public var element: ForyElementSummary? = nil

    public init(
        kind: String = "",
        fingerCount: Int32 = 0,
        center: ForyPoint? = nil,
        fromPoint: ForyPoint? = nil,
        toPoint: ForyPoint? = nil,
        startPoints: [ForyPoint] = [],
        endPoints: [ForyPoint] = [],
        scale: Double = 0,
        spread: Double = 0,
        endSpread: Double = 0,
        angle: Double = 0,
        radius: Double = 0,
        duration: Double = 0,
        startHold: Double = 0,
        hold: Double = 0,
        steps: Int32 = 0,
        element: ForyElementSummary? = nil
    ) {
        self.kind = kind
        self.fingerCount = fingerCount
        self.center = center
        self.fromPoint = fromPoint
        self.toPoint = toPoint
        self.startPoints = startPoints
        self.endPoints = endPoints
        self.scale = scale
        self.spread = spread
        self.endSpread = endSpread
        self.angle = angle
        self.radius = radius
        self.duration = duration
        self.startHold = startHold
        self.hold = hold
        self.steps = steps
        self.element = element
    }
}

public enum ForyRegistry {
    public static func create() -> Fory {
        let fory = Fory()
        try! fory.register(ForyRect.self, name: "ForyRect")
        try! fory.register(ForyPoint.self, name: "ForyPoint")
        try! fory.register(ForyTarget.self, name: "ForyTarget")
        try! fory.register(ForyRequestFrame.self, name: "ForyRequestFrame")
        try! fory.register(ForyResponseFrame.self, name: "ForyResponseFrame")
        try! fory.register(ForyEmptyPayload.self, name: "ForyEmptyPayload")
        try! fory.register(ForyFindMatch.self, name: "ForyFindMatch")
        try! fory.register(ForyErrorCandidate.self, name: "ForyErrorCandidate")
        try! fory.register(ForyAlertButton.self, name: "ForyAlertButton")
        try! fory.register(ForyAlertPayload.self, name: "ForyAlertPayload")
        try! fory.register(ForyErrorPayload.self, name: "ForyErrorPayload")
        try! fory.register(ForyElementState.self, name: "ForyElementState")
        try! fory.register(ForyElementHierarchy.self, name: "ForyElementHierarchy")
        try! fory.register(ForyDomElement.self, name: "ForyDomElement")
        try! fory.register(ForyDomPayload.self, name: "ForyDomPayload")
        try! fory.register(ForyScreenshotPayload.self, name: "ForyScreenshotPayload")
        try! fory.register(ForyElementSummary.self, name: "ForyElementSummary")
        try! fory.register(ForyWaitForPayload.self, name: "ForyWaitForPayload")
        try! fory.register(ForyHitView.self, name: "ForyHitView")
        try! fory.register(ForyTouchFinalState.self, name: "ForyTouchFinalState")
        try! fory.register(ForyPixelPostcondition.self, name: "ForyPixelPostcondition")
        try! fory.register(ForyActionPostcondition.self, name: "ForyActionPostcondition")
        try! fory.register(ForyElementPayload.self, name: "ForyElementPayload")
        try! fory.register(ForySwipePayload.self, name: "ForySwipePayload")
        try! fory.register(ForySimpleStringPayload.self, name: "ForySimpleStringPayload")
        try! fory.register(ForyProxyPayload.self, name: "ForyProxyPayload")
        try! fory.register(ForyRotatePayload.self, name: "ForyRotatePayload")
        try! fory.register(ForyActivateAppArgs.self, name: "ForyActivateAppArgs")
        try! fory.register(ForyTerminateAppArgs.self, name: "ForyTerminateAppArgs")
        try! fory.register(ForyRotateArgs.self, name: "ForyRotateArgs")
        try! fory.register(ForyDomArgs.self, name: "ForyDomArgs")
        try! fory.register(ForyWaitForArgs.self, name: "ForyWaitForArgs")
        try! fory.register(ForyInputArgs.self, name: "ForyInputArgs")
        try! fory.register(ForyTapArgs.self, name: "ForyTapArgs")
        try! fory.register(ForyLongPressArgs.self, name: "ForyLongPressArgs")
        try! fory.register(ForySwipeArgs.self, name: "ForySwipeArgs")
        try! fory.register(ForyDismissAlertArgs.self, name: "ForyDismissAlertArgs")
        try! fory.register(ForyDismissAlertByLabelArgs.self, name: "ForyDismissAlertByLabelArgs")
        try! fory.register(ForyProxyCAPushArgs.self, name: "ForyProxyCAPushArgs")
        try! fory.register(ForyWaitAppForegroundArgs.self, name: "ForyWaitAppForegroundArgs")
        try! fory.register(ForyWaitAppForegroundPayload.self, name: "ForyWaitAppForegroundPayload")
        try! fory.register(ForyMediaImportArgs.self, name: "ForyMediaImportArgs")
        try! fory.register(ForyMediaImportPayload.self, name: "ForyMediaImportPayload")
        try! fory.register(ForyGestureArgs.self, name: "ForyGestureArgs")
        try! fory.register(ForyGesturePayload.self, name: "ForyGesturePayload")
        return fory
    }
}

public func createFory() -> Fory {
    ForyRegistry.create()
}
