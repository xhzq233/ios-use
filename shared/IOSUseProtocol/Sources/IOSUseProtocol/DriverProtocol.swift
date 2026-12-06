import Foundation
import Fory

public enum IOSUseWaitForMatchMode: Int32, Sendable, CaseIterable, Equatable {
    /// Existing selector behavior: normalized exact match first, then normalized substring.
    case standard = 0
    /// Require a normalized full label/value match.
    case exact = 1
    /// Interpret the target as an ICU regular expression over the displayed label/value.
    case regex = 2
}

public enum IOSUseAlertSelectionMode: Int32, Sendable, CaseIterable, Equatable {
    case onlyButton = 0
    case index = 1
    case label = 2
    case visualPrimary = 3
}

public enum IOSUseAlertScope: Int32, Sendable, CaseIterable, Equatable {
    case any = 0
    case springboard = 1
    case activeApp = 2
}

/// Backend-neutral application state used on the Driver wire. Backends map
/// their native process/scene state into this enum instead of exposing XCTest.
public enum IOSUseAppState: Int32, Sendable, CaseIterable, Equatable {
    case unknown = 0
    case notRunning = 1
    case suspended = 2
    case background = 3
    case foreground = 4
}

public enum IOSUseProtocol {
    // MARK: Driver TCP / Fory frame limits

    /// TCP port used by the ios-use XCTest driver loopback server. Kept separate from WDA's common 8100.
    public static let defaultDriverPort: UInt16 = 8102
    /// Maximum length of one length-prefixed Fory frame. Must fit screenshot payloads.
    public static let maxFrameSizeBytes = 50 * 1024 * 1024
    /// Accept-loop backoff for the driver TCP server.
    public static let driverAcceptPollIntervalMicroseconds = 50_000
    /// Maximum time Simulator start waits for the driver TCP port after `simctl launch`.
    public static let simulatorDriverStartTimeoutSeconds = 10.0
    /// Simulator start port polling interval after `simctl launch`.
    public static let simulatorDriverStartPollIntervalMicroseconds = 100_000
    /// Maximum time Simulator config waits for the installed driver to answer after launch.
    public static let simulatorDriverConfigureProbeTimeoutSeconds = 10.0
    /// Simulator config probe polling interval after installing and launching the driver.
    public static let simulatorDriverConfigureProbePollMicroseconds = 200_000
    /// Time to wait from receiving a command until a driver response is ready.
    public static let commandTimeoutSeconds = 10
    /// Host-side socket read timeout. Must outlive the driver command watchdog long enough to receive the fatal frame.
    public static let commandSocketReadTimeoutSeconds = commandTimeoutSeconds + 2
    /// Label-target swipes may perform up to `maxScrollCount` gestures before
    /// returning a semantic boundary or limit result.
    public static let labelSwipeWatchdogTimeoutSeconds = 60.0
    /// Host-side socket read timeout for a label-target swipe.
    public static let labelSwipeSocketReadTimeoutSeconds = 62
    /// End-to-end deadline for one PhotoKit asset creation request.
    public static let mediaImportTimeoutSeconds = 120.0
    /// Driver dispatch watchdog; leaves room for the media command to return its own timeout.
    public static let mediaImportWatchdogTimeoutSeconds = mediaImportTimeoutSeconds + 2.0
    /// Host-side socket read timeout for media import.
    public static let mediaImportSocketReadTimeoutSeconds = Int(mediaImportWatchdogTimeoutSeconds) + 2
    /// Short window in which a newly requested Photos prompt must become inspectable.
    public static let mediaPermissionPromptDiscoveryTimeoutSeconds = 8.0
    /// Main-thread polling interval while looking for the newly requested Photos prompt.
    public static let mediaPermissionPromptPollIntervalSeconds = 0.1
    /// Maximum standalone alert observation window.
    public static let alertWaitMaximumTimeoutSeconds = 30.0
    /// Poll interval for standalone and triggered alert observation.
    public static let alertPollIntervalSeconds = 0.1
    /// Extra watchdog budget for alert discovery, snapshot verification, and tap.
    public static let alertWatchdogGraceSeconds = 2.0
    /// Extra host-side socket budget after the Driver alert watchdog.
    public static let alertSocketGraceSeconds = 2.0
    /// Maximum alert text included in command payloads and diagnostics.
    public static let alertTextLimit = 600
    /// Maximum label or identifier length included for an alert button.
    public static let alertButtonTextLimit = 200
    /// Extra time allowed for one normal in-flight driver operation (usually a
    /// snapshot) to finish after a `waitFor` deadline.
    public static let waitForWatchdogGraceSeconds = Double(commandTimeoutSeconds)
    /// Extra time for the host to receive a driver timeout response after its watchdog fires.
    public static let waitForSocketGraceSeconds = 2.0
    /// Initial delay before holder probes real-device driver TCP readiness after XCTest start returns.
    public static let realDeviceDriverReadinessInitialDelayMicroseconds = 200_000
    /// Poll interval while holder waits for real-device driver TCP readiness.
    public static let realDeviceDriverReadinessPollMicroseconds = 40_000
    /// Delay after a successful holder readiness probe before returning `start`.
    public static let realDeviceDriverReadinessPostSuccessDelayMicroseconds = 10_000
    /// Maximum time holder waits for the driver TCP port to accept connections after XCTest start returns.
    public static let realDeviceDriverReadinessTimeoutSeconds = 10.0
    /// Driver stop waits for the accept loop to exit for this many seconds.
    public static let serverStopTimeoutSeconds = 5
    /// TCP listen backlog for the driver server socket.
    public static let listenBacklog: Int32 = 5
    /// Shared conversion for elapsed-time log formatting.
    public static let millisecondsPerSecond = 1000.0
    /// Minimum explicit `--dom <ms>` delay. Bare `--dom` uses quiescence instead.
    public static let minimumPostDomMilliseconds = 100
    /// Retry window for a transient fresh-snapshot miss after a UI mutation.
    public static let postMutationSnapshotRetrySeconds = 1.0
    public static let postMutationSnapshotRetryPollSeconds = 0.05

    // MARK: Driver UI semantics

    /// SpringBoard bundle id. Excluded from cached foreground app reuse.
    public static let springboardBundleId = "com.apple.springboard"
    /// `activateApp` wait budget for target app to become foreground.
    public static let appForegroundTimeoutSeconds = 10.0
    /// `terminateApp` wait budget for target app to leave foreground/running state.
    public static let appTerminationTimeoutSeconds = 5.0
    /// App lifecycle polling interval used by activate/terminate waits.
    public static let appStatePollIntervalSeconds = 0.05
    /// Extra watchdog time for an in-flight foreground/snapshot sample.
    public static let appForegroundWatchdogGraceSeconds = Double(commandTimeoutSeconds)
    /// Extra time for the host to receive a readiness timeout response.
    public static let appForegroundSocketGraceSeconds = 2.0
    /// `waitFor` default timeout when caller omits `--timeout`.
    public static let waitForDefaultTimeoutSeconds = 10.0
    /// Upper bound for an explicit UI wait. This also catches accidental millisecond values such as 20000.
    public static let waitForMaximumTimeoutSeconds = 300.0
    /// `waitFor` raw-find polling interval.
    public static let waitForPollIntervalMilliseconds = 100
    /// Conversion used by `usleep` callers.
    public static let microsecondsPerMillisecond = 1000
    /// Delay after tapping an input target before typing.
    public static let inputPostTapFocusSettleSeconds = 0.2
    /// Default long-press duration when caller omits `--duration`.
    public static let defaultLongPressDurationSeconds = 0.5
    /// Default target ratio for element-relative points when no axis-specific value is supplied.
    public static let defaultTargetRatio = 0.5
    /// Default gesture distance ratio for swipe/scroll relative to the scroll frame.
    public static let scrollTouchProportion = 0.75
    /// Press duration before scroll drag.
    public static let touchPressDuration = 0.03
    /// Hold duration after scroll drag.
    public static let touchHoldDuration = 0.07
    /// Scroll drag velocity.
    public static let touchVelocity = 350.0
    /// Delay between repeated scroll attempts.
    public static let scrollSettleInterval = 0.1
    /// Minimum useful point-swipe distance and reported min drag distance.
    public static let fuzzyPointThreshold = 20.0
    /// Maximum segments for precise vector scroll.
    public static let preciseScrollMaxSegments = 20
    /// Maximum scroll attempts for label/anchor based swipe.
    public static let maxScrollCount = 25
    /// JPEG quality used by screenshot command.
    public static let screenshotJpegQuality = 0.8
    /// Driver-side HTTP port used to serve proxy CA certificate to Settings.
    public static let proxyCAPort: UInt16 = 9088
    /// Driver-side HTTP path for proxy CA certificate download.
    public static let proxyCAPath = "/ca.cer"
    /// Same-rect merge tolerance for clean tree rule 4.
    public static let rectApproxEqualEpsilon = 0.5
    /// Maximum fuzzy suggestions returned by rawFind diagnostics.
    public static let fuzzyMaxSuggestionCount = 3
    /// Query length at or below this value disables fuzzy suggestions.
    public static let fuzzyNoSuggestionMaxLength = 1
    /// Query length at or below this value uses near-typo threshold.
    public static let fuzzyNearTypoMaxLength = 4
    /// Query length at or below this value uses medium-typo threshold.
    public static let fuzzyMediumTypoMaxLength = 8
    /// Edit distance threshold for short fuzzy queries.
    public static let fuzzyNearTypoThreshold = 1
    /// Edit distance threshold for medium fuzzy queries.
    public static let fuzzyMediumTypoThreshold = 2
    /// Edit distance threshold for long fuzzy queries.
    public static let fuzzyLongTypoThreshold = 3
    /// Maximum structured candidates attached to one driver error payload.
    public static let errorCandidateLimit = 5
    /// Scale used to round geometry values before serialization.
    public static let sanitizedDecimalScale = 10.0

    // MARK: Driver multitouch / gesture defaults

    /// Minimum separation between two fingers in App logical points.
    public static let gestureMinimumSeparationPoints = 20.0
    /// Minimum inset from app frame edges for synthesized multi-finger coordinates.
    public static let gestureEdgeInsetPoints = 16.0
    /// Brief dwell after simultaneous touch-down so UIKit enters `.began` cleanly.
    public static let gesturePreMoveDwellSeconds = touchPressDuration
    /// Default pre-lift hold duration to zero residual velocity/inertia.
    public static let gestureDefaultHoldSeconds = touchHoldDuration
    /// Default pinch duration in seconds (400ms).
    public static let gesturePinchDefaultDurationSeconds = 0.4
    /// Default pinch axis angle in degrees.
    public static let gesturePinchDefaultAngleDegrees = 45.0
    /// Default starting finger spacing for zoom-in pinch (scale > 1).
    public static let gesturePinchDefaultZoomInSpreadPoints = 140.0
    /// Default starting finger spacing for zoom-out pinch (scale < 1).
    public static let gesturePinchDefaultZoomOutSpreadPoints = 280.0
    /// Default two-finger pan duration in seconds (350ms).
    public static let gesturePanDefaultDurationSeconds = 0.35
    /// Default two-finger pan spacing orthogonal to motion.
    public static let gesturePanDefaultSpreadPoints = 100.0
    /// Default two-finger rotate duration in seconds (400ms).
    public static let gestureRotateDefaultDurationSeconds = 0.4
    /// Default two-finger rotate radius from center.
    public static let gestureRotateDefaultRadiusPoints = 100.0
    /// Default single-finger drag duration in seconds (350ms).
    public static let gestureDragDefaultDurationSeconds = 0.35
    /// Default single-finger drag start hold duration in seconds.
    public static let gestureDragDefaultStartHoldSeconds = 0.0
    /// Minimum interpolated steps for gesture motion.
    public static let gestureMinimumSteps: Int32 = 12
    /// Maximum interpolated steps for gesture motion.
    public static let gestureMaximumSteps: Int32 = 600
    /// Target frame interval (~60Hz) for default step counts.
    public static let gestureTargetStepIntervalSeconds = 0.016
    /// Maximum degrees per step for circular rotation arc sampling.
    public static let gestureRotateMaxDegreesPerStep = 6.0
    /// Upper bound for individual gesture timing parameters (duration/startHold/hold).
    public static let gestureMaximumDurationSeconds = 30.0
    /// Driver watchdog headroom above gesture synthesis time.
    public static let gestureWatchdogGraceSeconds = 8.0
    /// Host socket read grace beyond driver gesture watchdog.
    public static let gestureSocketGraceSeconds = 2.0

    public static func defaultGestureDurationSeconds(for kind: IOSUseGestureKind) -> Double {
        switch kind {
        case .pinch: return gesturePinchDefaultDurationSeconds
        case .pan: return gesturePanDefaultDurationSeconds
        case .rotate: return gestureRotateDefaultDurationSeconds
        case .drag: return gestureDragDefaultDurationSeconds
        }
    }

    public static func defaultGestureSteps(
        kind: IOSUseGestureKind,
        durationSeconds: Double,
        angleDegrees: Double = 0
    ) -> Int32 {
        let clampedDuration = durationSeconds.isFinite
            ? min(max(0, durationSeconds), gestureMaximumDurationSeconds)
            : defaultGestureDurationSeconds(for: kind)
        let timeSteps = Int32((clampedDuration / gestureTargetStepIntervalSeconds).rounded())
        var steps = max(gestureMinimumSteps, timeSteps)
        if kind == .rotate && angleDegrees.isFinite {
            let angleSteps = Int32(ceil(abs(angleDegrees) / gestureRotateMaxDegreesPerStep))
            steps = max(steps, angleSteps)
        }
        return min(steps, gestureMaximumSteps)
    }

    public static func gestureWatchdogTimeoutSeconds(
        duration: Double,
        startHold: Double = 0,
        hold: Double = gestureDefaultHoldSeconds
    ) -> Double {
        let resolvedDuration = duration.isFinite
            ? (duration > 0 ? min(duration, gestureMaximumDurationSeconds) : gesturePinchDefaultDurationSeconds)
            : gestureMaximumDurationSeconds
        let resolvedStartHold = startHold.isFinite
            ? min(max(0, startHold), gestureMaximumDurationSeconds)
            : gestureMaximumDurationSeconds
        let resolvedHold: Double
        if !hold.isFinite {
            resolvedHold = gestureMaximumDurationSeconds
        } else if hold < 0 {
            resolvedHold = gestureDefaultHoldSeconds
        } else {
            resolvedHold = min(hold, gestureMaximumDurationSeconds)
        }
        let total = gesturePreMoveDwellSeconds + resolvedStartHold + resolvedDuration + resolvedHold
        return max(Double(commandTimeoutSeconds), ceil(total + gestureWatchdogGraceSeconds))
    }

    public static func gestureSocketReadTimeoutSeconds(
        duration: Double,
        startHold: Double = 0,
        hold: Double = gestureDefaultHoldSeconds
    ) -> Int {
        Int(ceil(gestureWatchdogTimeoutSeconds(duration: duration, startHold: startHold, hold: hold) + gestureSocketGraceSeconds))
    }

    public static func gestureWatchdogTimeoutSeconds(_ args: ForyGestureArgs) -> Double {
        let defaultDuration = IOSUseGestureKind(rawValue: args.kind)
            .map(defaultGestureDurationSeconds(for:)) ?? gesturePinchDefaultDurationSeconds
        let effectiveDuration = args.duration > 0 ? args.duration : defaultDuration
        return gestureWatchdogTimeoutSeconds(
            duration: effectiveDuration,
            startHold: args.startHold,
            hold: args.hold
        )
    }

    public static func gestureSocketReadTimeoutSeconds(_ args: ForyGestureArgs) -> Int {
        let defaultDuration = IOSUseGestureKind(rawValue: args.kind)
            .map(defaultGestureDurationSeconds(for:)) ?? gesturePinchDefaultDurationSeconds
        let effectiveDuration = args.duration > 0 ? args.duration : defaultDuration
        return gestureSocketReadTimeoutSeconds(
            duration: effectiveDuration,
            startHold: args.startHold,
            hold: args.hold
        )
    }

    public static func resolvedWaitForTimeoutSeconds(_ requested: Double) -> Double {
        requested > 0 ? requested : waitForDefaultTimeoutSeconds
    }

    public static func waitForWatchdogTimeoutSeconds(_ requested: Double) -> Double {
        let resolved = resolvedWaitForTimeoutSeconds(requested)
        // The driver validates the original request on the main thread. Bound
        // the pre-dispatch watchdog calculation first so a malformed wire value
        // such as infinity cannot overflow when converted to milliseconds.
        let bounded = resolved.isFinite
            ? min(resolved, waitForMaximumTimeoutSeconds)
            : waitForMaximumTimeoutSeconds
        return bounded + waitForWatchdogGraceSeconds
    }

    public static func waitForSocketReadTimeoutSeconds(_ requested: Double) -> Int {
        Int(ceil(waitForWatchdogTimeoutSeconds(requested) + waitForSocketGraceSeconds))
    }

    public static func dismissAlertWatchdogTimeoutSeconds(_ requested: Double) -> Double {
        let bounded = requested.isFinite
            ? min(max(0, requested), alertWaitMaximumTimeoutSeconds)
            : alertWaitMaximumTimeoutSeconds
        return max(Double(commandTimeoutSeconds), bounded + alertWatchdogGraceSeconds)
    }

    public static func dismissAlertSocketReadTimeoutSeconds(_ requested: Double) -> Int {
        Int(ceil(dismissAlertWatchdogTimeoutSeconds(requested) + alertSocketGraceSeconds))
    }

    public static func swipeFindsTarget(_ args: ForySwipeArgs) -> Bool {
        args.findTarget.point == nil && !args.findTarget.label.isEmpty
    }

    public static func swipeWatchdogTimeoutSeconds(_ args: ForySwipeArgs) -> Double {
        swipeFindsTarget(args)
            ? labelSwipeWatchdogTimeoutSeconds
            : Double(commandTimeoutSeconds)
    }

    public static func swipeSocketReadTimeoutSeconds(_ args: ForySwipeArgs) -> Int {
        swipeFindsTarget(args)
            ? labelSwipeSocketReadTimeoutSeconds
            : commandSocketReadTimeoutSeconds
    }

    public static func resolvedAppForegroundTimeoutSeconds(_ requested: Double) -> Double {
        requested > 0 ? requested : appForegroundTimeoutSeconds
    }

    public static func appForegroundWatchdogTimeoutSeconds(_ requested: Double) -> Double {
        let resolved = resolvedAppForegroundTimeoutSeconds(requested)
        let bounded = resolved.isFinite
            ? min(resolved, waitForMaximumTimeoutSeconds)
            : waitForMaximumTimeoutSeconds
        return bounded + appForegroundWatchdogGraceSeconds
    }

    public static func appForegroundSocketReadTimeoutSeconds(_ requested: Double) -> Int {
        Int(ceil(appForegroundWatchdogTimeoutSeconds(requested) + appForegroundSocketGraceSeconds))
    }

    // MARK: Host-side logs / proxy

    /// Real-device oslog default collection window when caller omits timeout.
    public static let oslogDefaultCollectTimeoutSeconds = 5.0
    /// Simulator oslog default `log show --last` window.
    public static let oslogDefaultSimulatorLastSeconds = 10.0
    /// Poll interval while collecting real-device OS logs.
    public static let oslogPollMilliseconds = 200
    /// Default mitmdump listen port used by `proxy start`.
    public static let proxyMitmdumpPort = 9080
    /// Grace period before killing mitmdump with SIGKILL.
    public static let proxyProcessGraceMilliseconds = 3_000
    /// Poll interval while waiting for mitmdump to exit after SIGTERM.
    public static let proxyProcessExitPollMicroseconds = 100_000
    /// Timeout while waiting for mitmdump port readiness.
    public static let proxyWaitPortTimeoutMilliseconds = 5_000
    /// Poll interval while waiting for mitmdump port readiness.
    public static let proxyWaitPortPollMilliseconds = 200
    /// Timeout while waiting for mitmproxy to generate CA material.
    public static let mitmproxyCAGenerationTimeoutMilliseconds = 10_000
    /// Poll interval while waiting for mitmproxy CA generation.
    public static let mitmproxyCAGenerationPollMilliseconds = 200
    /// Timeout for os_trace_relay StartActivity acknowledgement.
    public static let osTraceActivityStartTimeoutSeconds = 5.0
    /// Short read slice used while streaming os_trace_relay activity.
    public static let osTraceActivityReadPollSeconds = 0.25
}

public enum IOSUseErrorCategory {
    public static let validation = "validation"
    public static let session = "session"
    public static let protocolFailure = "protocol"
    public static let lookup = "lookup"
    public static let action = "action"
    public static let timeout = "timeout"
    public static let postcondition = "postcondition"
    public static let authorization = "authorization"
    public static let internalFailure = "internal"

}

public enum IOSUseErrorCode {
    public static let invalidArguments = "invalid_arguments"
    public static let noActiveSession = "no_active_session"
    public static let appNotFound = "app_not_found"
    public static let elementNotFound = "element_not_found"
    public static let elementAmbiguous = "element_ambiguous"
    public static let elementNotActionable = "element_not_actionable"
    public static let snapshotFailed = "snapshot_failed"
    public static let gestureFailed = "gesture_failed"
    public static let inputFailed = "input_failed"
    public static let scrollBoundary = "scroll_boundary"
    public static let scrollAnchorRequired = "scroll_anchor_required"
    public static let scrollNoEffect = "scroll_no_effect"
    public static let scrollUnavailable = "scroll_unavailable"
    public static let scrollLimitReached = "scroll_limit_reached"
    public static let waitTimedOut = "wait_timed_out"
    public static let proxyConfigurationFailed = "proxy_configuration_failed"
    public static let unknownCommand = "unknown_command"
    public static let driverWatchdogTimeout = "driver_watchdog_timeout"
    public static let dispatchFailed = "dispatch_failed"
    public static let internalFailure = "internal_failure"
    public static let postconditionFailed = "postcondition_failed"
    public static let appForegroundTimedOut = "app_foreground_timed_out"
    public static let appSnapshotTimedOut = "app_snapshot_timed_out"
    public static let mediaSourceUnreadable = "media_source_unreadable"
    public static let unsupportedMediaType = "unsupported_media_type"
    public static let driverFrameTooLarge = "driver_frame_too_large"
    public static let photosAddPermissionDenied = "photos_add_permission_denied"
    public static let photosAddPermissionRestricted = "photos_add_permission_restricted"
    public static let photosAuthorizationTimedOut = "photos_authorization_timed_out"
    public static let photosPermissionInteractionRequired = "photos_permission_interaction_required"
    public static let mediaImportTimedOut = "media_import_timed_out"
    public static let mediaImportFailed = "media_import_failed"
    public static let alertAmbiguous = "alert_ambiguous"
    public static let alertSelectionInvalid = "alert_selection_invalid"
    public static let alertChangedBeforeAction = "alert_changed_before_action"
    public static let preexistingAlert = "preexisting_alert"
    public static let alertNotFound = "alert_not_found"
    public static let alertWaitTimedOut = "alert_wait_timed_out"

}

public enum IOSUseErrorPhase {
    public static let validation = "validation"
    public static let session = "session"
    public static let lookup = "lookup"
    public static let snapshot = "snapshot"
    public static let interaction = "interaction"
    public static let wait = "wait"
    public static let dispatch = "dispatch"
    public static let postcondition = "postcondition"
    public static let authorization = "authorization"

}

public enum IOSUseDeviceOrientation: String, CaseIterable, Sendable {
    case portrait
    case portraitUpsideDown = "portrait-upside-down"
    case landscapeLeft = "landscape-left"
    case landscapeRight = "landscape-right"
}

public enum IOSUseGestureKind: String, CaseIterable, Sendable {
    case pinch
    case pan
    case rotate
    case drag
}

public enum IOSUseCandidateRejection {
    public static let snapshotInvisible = "snapshot_invisible"
    public static let ancestorInvisible = "ancestor_invisible"
    public static let emptyVisibleFrame = "empty_visible_frame"
    public static let outsideAppBounds = "outside_app_bounds"
    public static let zeroAreaFrame = "zero_area_frame"
    public static let traitMismatch = "trait_mismatch"
    public static let childIndexOutOfRange = "child_index_out_of_range"

}

public enum DriverCommand: String, CaseIterable, Sendable {
    case activateApp
    case terminateApp
    case home
    case rotate
    case proxyCAPush
    case screenshot
    case dom
    case tap
    case longPress
    case input
    case swipe
    case gesture
    case waitFor
    case dismissAlert
    case dismissAlertByLabel
    case waitAppForeground
    case mediaImport
}

public struct DriverCommandMetadata: Equatable, Sendable {
    public let command: DriverCommand
    public let argsTypeName: String?
    public let payloadTypeName: String?
    public let mutatesUI: Bool

    public init(command: DriverCommand, argsTypeName: String?, payloadTypeName: String?, mutatesUI: Bool) {
        self.command = command
        self.argsTypeName = argsTypeName
        self.payloadTypeName = payloadTypeName
        self.mutatesUI = mutatesUI
    }
}

public protocol DriverCommandBinding {
    associatedtype Args: Serializer where Args.Target == Args
    associatedtype Payload: Serializer where Payload.Target == Payload

    static var command: DriverCommand { get }
}

public enum ActivateAppCommand: DriverCommandBinding {
    public typealias Args = ForyActivateAppArgs
    public typealias Payload = ForyEmptyPayload
    public static let command = DriverCommand.activateApp
}

public enum TerminateAppCommand: DriverCommandBinding {
    public typealias Args = ForyTerminateAppArgs
    public typealias Payload = ForyEmptyPayload
    public static let command = DriverCommand.terminateApp
}

public enum RotateCommand: DriverCommandBinding {
    public typealias Args = ForyRotateArgs
    public typealias Payload = ForyRotatePayload
    public static let command = DriverCommand.rotate
}

public enum DomCommand: DriverCommandBinding {
    public typealias Args = ForyDomArgs
    public typealias Payload = ForyDomPayload
    public static let command = DriverCommand.dom
}

public enum WaitForCommand: DriverCommandBinding {
    public typealias Args = ForyWaitForArgs
    public typealias Payload = ForyWaitForPayload
    public static let command = DriverCommand.waitFor
}

public enum TapCommand: DriverCommandBinding {
    public typealias Args = ForyTapArgs
    public typealias Payload = ForyElementPayload
    public static let command = DriverCommand.tap
}

public enum LongPressCommand: DriverCommandBinding {
    public typealias Args = ForyLongPressArgs
    public typealias Payload = ForyElementPayload
    public static let command = DriverCommand.longPress
}

public enum InputCommand: DriverCommandBinding {
    public typealias Args = ForyInputArgs
    public typealias Payload = ForyEmptyPayload
    public static let command = DriverCommand.input
}

public enum SwipeCommand: DriverCommandBinding {
    public typealias Args = ForySwipeArgs
    public typealias Payload = ForySwipePayload
    public static let command = DriverCommand.swipe
}

public enum GestureCommand: DriverCommandBinding {
    public typealias Args = ForyGestureArgs
    public typealias Payload = ForyGesturePayload
    public static let command = DriverCommand.gesture
}

public enum DismissAlertCommand: DriverCommandBinding {
    public typealias Args = ForyDismissAlertArgs
    public typealias Payload = ForyAlertPayload
    public static let command = DriverCommand.dismissAlert
}

public enum DismissAlertByLabelCommand: DriverCommandBinding {
    public typealias Args = ForyDismissAlertByLabelArgs
    public typealias Payload = ForyAlertPayload
    public static let command = DriverCommand.dismissAlertByLabel
}

public enum WaitAppForegroundCommand: DriverCommandBinding {
    public typealias Args = ForyWaitAppForegroundArgs
    public typealias Payload = ForyWaitAppForegroundPayload
    public static let command = DriverCommand.waitAppForeground
}

public enum ProxyCAPushCommand: DriverCommandBinding {
    public typealias Args = ForyProxyCAPushArgs
    public typealias Payload = ForyProxyPayload
    public static let command = DriverCommand.proxyCAPush
}

public enum MediaImportCommand: DriverCommandBinding {
    public typealias Args = ForyMediaImportArgs
    public typealias Payload = ForyMediaImportPayload
    public static let command = DriverCommand.mediaImport
}

public extension DriverCommand {
    var metadata: DriverCommandMetadata {
        switch self {
        case .activateApp:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyActivateAppArgs.self), payloadTypeName: nil, mutatesUI: true)
        case .terminateApp:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyTerminateAppArgs.self), payloadTypeName: nil, mutatesUI: true)
        case .home:
            DriverCommandMetadata(command: self, argsTypeName: nil, payloadTypeName: nil, mutatesUI: true)
        case .rotate:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyRotateArgs.self), payloadTypeName: String(describing: ForyRotatePayload.self), mutatesUI: true)
        case .proxyCAPush:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyProxyCAPushArgs.self), payloadTypeName: String(describing: ForyProxyPayload.self), mutatesUI: true)
        case .screenshot:
            DriverCommandMetadata(command: self, argsTypeName: nil, payloadTypeName: String(describing: ForyScreenshotPayload.self), mutatesUI: false)
        case .dom:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyDomArgs.self), payloadTypeName: String(describing: ForyDomPayload.self), mutatesUI: false)
        case .tap:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyTapArgs.self), payloadTypeName: String(describing: ForyElementPayload.self), mutatesUI: true)
        case .longPress:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyLongPressArgs.self), payloadTypeName: String(describing: ForyElementPayload.self), mutatesUI: true)
        case .input:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyInputArgs.self), payloadTypeName: nil, mutatesUI: true)
        case .swipe:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForySwipeArgs.self), payloadTypeName: String(describing: ForySwipePayload.self), mutatesUI: true)
        case .gesture:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyGestureArgs.self), payloadTypeName: String(describing: ForyGesturePayload.self), mutatesUI: true)
        case .waitFor:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyWaitForArgs.self), payloadTypeName: String(describing: ForyWaitForPayload.self), mutatesUI: false)
        case .dismissAlert:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyDismissAlertArgs.self), payloadTypeName: String(describing: ForyAlertPayload.self), mutatesUI: true)
        case .dismissAlertByLabel:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyDismissAlertByLabelArgs.self), payloadTypeName: String(describing: ForyAlertPayload.self), mutatesUI: true)
        case .waitAppForeground:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyWaitAppForegroundArgs.self), payloadTypeName: String(describing: ForyWaitAppForegroundPayload.self), mutatesUI: false)
        case .mediaImport:
            DriverCommandMetadata(command: self, argsTypeName: String(describing: ForyMediaImportArgs.self), payloadTypeName: String(describing: ForyMediaImportPayload.self), mutatesUI: false)
        }
    }
}

public struct DriverFrameNames: Sendable {
    public static let request = "ForyRequestFrame"
    public static let response = "ForyResponseFrame"

    private init() {}
}
