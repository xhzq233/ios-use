import Foundation
import IOSUseProtocol

public enum ParsedCommand: Equatable, Sendable {
    case du
    case status(StatusOptions)
    case config(ConfigOptions)
    case start(StartOptions)
    case stop
    case install(AppInstallOptions)
    case uninstall(AppUninstallOptions)
    case file(SandboxFileCommand)
    case apps(AppsOptions)
    case ddiMount(DDIMountOptions)
    case open(OpenURLOptions)
    case appLifecycle(AppLifecycleOptions)
    case oslog(OSLogOptions)
    case driver(DriverAction)
    case capture(CaptureOptions)
    case mediaImport(MediaImportOptions)
    case proxy(ProxyCommand)
    case debug(DebugOptions)
    case uiTree(UITreeOptions)

    public var commandName: String {
        switch self {
        case .du: return "du"
        case .status: return "status"
        case .config: return "config"
        case .start: return "start"
        case .stop: return "stop"
        case .install: return "install"
        case .uninstall: return "uninstall"
        case .file(let command): return "file \(command.subcommand)"
        case .apps: return "apps"
        case .ddiMount: return "ddi-mount"
        case .open: return "open"
        case .appLifecycle(let options): return options.action.commandName
        case .oslog: return "oslog"
        case .driver(let action): return action.name
        case .capture: return "capture"
        case .mediaImport: return "media import"
        case .proxy(let command): return "proxy \(command.subcommand)"
        case .debug: return "debug"
        case .uiTree: return "ui-tree"
        }
    }
}

public struct ParsedInvocation: Equatable, Sendable {
    public var command: ParsedCommand
    public var json: Bool
    public var deviceID: String?

    public init(
        command: ParsedCommand,
        json: Bool = false,
        deviceID: String? = nil
    ) {
        self.command = command
        self.json = json
        self.deviceID = deviceID
    }
}

public struct StatusOptions: Equatable, Sendable {
    public var verbose = false

    public init(verbose: Bool = false) {
        self.verbose = verbose
    }
}

public struct ConfigOptions: Equatable, Sendable {
    public var udid: String?
    public var list = false
    public var simulator = false
    public var verbose = false
    public var playCover = false
    public var macDevice: String?
    public var macChrome: String?
    public var macWindowMode: String?
    public var macVolume: Int?
    public var macMute: Bool?

    public init(
        udid: String? = nil,
        list: Bool = false,
        simulator: Bool = false,
        verbose: Bool = false,
        playCover: Bool = false
    ) {
        self.udid = udid
        self.list = list
        self.simulator = simulator
        self.verbose = verbose
        self.playCover = playCover
    }
}

public struct SessionOptions: Equatable, Sendable {
    public var udid: String?
    public var verbose = false

    public init(udid: String? = nil, verbose: Bool = false) {
        self.udid = udid
        self.verbose = verbose
    }
}

public struct StartOptions: Equatable, Sendable {
    public var connectionPath: String?
    public var udid: String?
    public var verbose = false
    public var mac = false
    public var appPath: String?
    public var log = false
    public var timeout: Double = 60

    public init(
        udid: String? = nil,
        verbose: Bool = false,
        mac: Bool = false,
        appPath: String? = nil,
        log: Bool = false,
        timeout: Double = 60
    ) {
        self.udid = udid
        self.verbose = verbose
        self.mac = mac
        self.appPath = appPath
        self.log = log
        self.timeout = timeout
    }
}

public struct DebugOptions: Equatable, Sendable {
    public var script: String?
    public var stream: Bool
    public var reset: Bool

    public init(
        script: String? = nil,
        stream: Bool = false,
        reset: Bool = false
    ) {
        self.script = script
        self.stream = stream
        self.reset = reset
    }
}

public struct UITreeOptions: Equatable, Sendable {
    public var target: String?
    public var depth: Int

    public init(target: String? = nil, depth: Int = 8) {
        self.target = target
        self.depth = depth
    }
}

public struct AppInstallOptions: Equatable, Sendable {
    public var ipaPath: String
    public var udid: String?
    public var verbose: Bool

    public init(ipaPath: String, udid: String? = nil, verbose: Bool = false) {
        self.ipaPath = ipaPath
        self.udid = udid
        self.verbose = verbose
    }
}

public struct AppUninstallOptions: Equatable, Sendable {
    public var bundleID: String
    public var udid: String?
    public var verbose: Bool

    public init(bundleID: String, udid: String? = nil, verbose: Bool = false) {
        self.bundleID = bundleID
        self.udid = udid
        self.verbose = verbose
    }
}

public struct AppsOptions: Equatable, Sendable {
    public var udid: String?
    public var includeSystem: Bool
    public var json: Bool

    public init(udid: String? = nil, includeSystem: Bool = false, json: Bool = false) {
        self.udid = udid
        self.includeSystem = includeSystem
        self.json = json
    }
}

public struct DDIMountOptions: Equatable, Sendable {
    public var path: String?
    public var udid: String?

    public init(path: String? = nil, udid: String? = nil) {
        self.path = path
        self.udid = udid
    }
}

public struct OpenURLOptions: Equatable, Sendable {
    public var url: String
    public var bundleID: String?
    public var session: SessionOptions
    public var dom: Bool
    public var postDom: PostDomMode? = nil

    public init(url: String, bundleID: String? = nil, session: SessionOptions = SessionOptions(), dom: Bool = false) {
        self.url = url
        self.bundleID = bundleID
        self.session = session
        self.dom = dom
    }
}

public struct AppLifecycleOptions: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case activate
        case terminate

        public var commandName: String {
            switch self {
            case .activate: return "activateApp"
            case .terminate: return "terminateApp"
            }
        }
    }

    public var action: Action
    public var bundleID: String
    public var session: SessionOptions
    public var terminateExisting: Bool
    public var log: Bool
    public var postDom: PostDomMode? = nil

    public init(
        action: Action,
        bundleID: String,
        session: SessionOptions = SessionOptions(),
        terminateExisting: Bool = false,
        log: Bool = false
    ) {
        self.action = action
        self.bundleID = bundleID
        self.session = session
        self.terminateExisting = terminateExisting
        self.log = log
    }
}

public struct OSLogOptions: Equatable, Sendable {
    public struct SourceFilter: Equatable, Sendable {
        public var process: String?
        public var pid: Int?

        public init(process: String? = nil, pid: Int? = nil) {
            self.process = process
            self.pid = pid
        }
    }

    public var pattern: String?
    public var flags: String?
    public var timeout: Double?
    public var source: SourceFilter
    public var session: SessionOptions

    public init(pattern: String? = nil, flags: String? = nil, timeout: Double? = nil, source: SourceFilter = SourceFilter(), session: SessionOptions = SessionOptions()) {
        self.pattern = pattern
        self.flags = flags
        self.timeout = timeout
        self.source = source
        self.session = session
    }
}

public struct CaptureOptions: Equatable, Sendable {
    public var duration: Double
    public var fps: Double
    public var name: String?
    public var keepChangedFrames: Bool

    public init(duration: Double, fps: Double = 10, name: String? = nil, keepChangedFrames: Bool = false) {
        self.duration = duration
        self.fps = fps
        self.name = name
        self.keepChangedFrames = keepChangedFrames
    }
}

public struct MediaImportOptions: Equatable, Sendable {
    public var path: String

    public init(path: String) {
        self.path = path
    }
}

public enum AlertSelectionOption: Equatable, Sendable {
    case onlyButton
    case index(Int)
    case label(String)
    case visualPrimary
}

public enum AlertScopeOption: String, Equatable, Sendable {
    case any
    case springboard
    case app
}

public struct DismissAlertOptions: Equatable, Sendable {
    public var selection: AlertSelectionOption
    public var scope: AlertScopeOption
    public var wait: Double
    public var postDom: PostDomMode? = nil

    public init(
        selection: AlertSelectionOption = .onlyButton,
        scope: AlertScopeOption = .any,
        wait: Double = 0
    ) {
        self.selection = selection
        self.scope = scope
        self.wait = wait
    }
}

public enum PostDomMode: Equatable, Sendable {
    case afterQuiescence
    case afterMilliseconds(Int)
    case diffAfterQuiescence
    case diffAfterMilliseconds(Int)

    var diff: Bool {
        switch self {
        case .diffAfterQuiescence, .diffAfterMilliseconds: return true
        default: return false
        }
    }

    var milliseconds: Int? {
        switch self {
        case .afterMilliseconds(let value), .diffAfterMilliseconds(let value): return value
        default: return nil
        }
    }
}

public struct GestureOptions: Equatable, Sendable {
    public var kind: IOSUseGestureKind
    public var center: String?
    public var from: String?
    public var to: String?
    public var scale: Double?
    public var spread: Double?
    public var angle: Double?
    public var radius: Double?
    public var duration: Double?
    public var startHold: Double?
    public var hold: Double?
    public var steps: Int32?
    public var traits: String?
    public var cindex: Int32?
    public var postDom: PostDomMode?

    public init(
        kind: IOSUseGestureKind,
        center: String? = nil,
        from: String? = nil,
        to: String? = nil,
        scale: Double? = nil,
        spread: Double? = nil,
        angle: Double? = nil,
        radius: Double? = nil,
        duration: Double? = nil,
        startHold: Double? = nil,
        hold: Double? = nil,
        steps: Int32? = nil,
        traits: String? = nil,
        cindex: Int32? = nil,
        postDom: PostDomMode? = nil
    ) {
        self.kind = kind
        self.center = center
        self.from = from
        self.to = to
        self.scale = scale
        self.spread = spread
        self.angle = angle
        self.radius = radius
        self.duration = duration
        self.startHold = startHold
        self.hold = hold
        self.steps = steps
        self.traits = traits
        self.cindex = cindex
        self.postDom = postDom
    }
}

public enum DriverAction: Equatable, Sendable {
    case tap(target: String, offset: String?, offsetRatio: String?, traits: String?, cindex: Int32?, postDom: PostDomMode?)
    case longPress(target: String, duration: Int?, traits: String?, cindex: Int32?, postDom: PostDomMode?)
    case input(tap: String?, content: String, delete: Int, enter: Bool, traits: String?, cindex: Int32?, postDom: PostDomMode?, replace: Bool = false)
    case swipe(to: String?, from: String?, find: String? = nil, dir: String?, distance: Double?, traits: String?, cindex: Int32?, postDom: PostDomMode?)
    case gesture(GestureOptions)
    case dom(raw: Bool, waitQuiescence: Bool, diff: Bool = false)
    case screenshot(name: String?, ocr: Bool)
    case waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?, gone: Bool, matchMode: IOSUseWaitForMatchMode)
    case activateApp(bundleId: String)
    case terminateApp(bundleId: String)
    case home(postDom: PostDomMode? = nil)
    case rotate(orientation: IOSUseDeviceOrientation, postDom: PostDomMode?)
    case dismissAlert(DismissAlertOptions)

    var observesDom: Bool {
        switch self {
        case .dom: return true
        case .tap(_, _, _, _, _, let mode), .longPress(_, _, _, _, let mode),
             .input(_, _, _, _, _, _, let mode, _), .swipe(_, _, _, _, _, _, _, let mode),
             .rotate(_, let mode), .home(let mode): return mode != nil
        case .gesture(let options): return options.postDom != nil
        case .dismissAlert(let options): return options.postDom != nil
        default: return false
        }
    }

    public var name: String {
        switch self {
        case .tap: return "tap"
        case .longPress: return "longpress"
        case .input: return "input"
        case .swipe: return "swipe"
        case .gesture(let options): return "gesture \(options.kind.rawValue)"
        case .dom: return "dom"
        case .screenshot: return "screenshot"
        case .waitFor: return "waitFor"
        case .activateApp: return "activateApp"
        case .terminateApp: return "terminateApp"
        case .home: return "home"
        case .rotate: return "rotate"
        case .dismissAlert: return "dismissAlert"
        }
    }
}

public extension DriverAction {
    /// Source-compatible convenience for callers that do not need disappearance semantics.
    static func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?) -> DriverAction {
        .waitFor(label: label, timeout: timeout, traits: traits, cindex: cindex, gone: false, matchMode: .standard)
    }

    static func waitFor(label: String, timeout: Double?, traits: String?, cindex: Int32?, gone: Bool) -> DriverAction {
        .waitFor(label: label, timeout: timeout, traits: traits, cindex: cindex, gone: gone, matchMode: .standard)
    }

    /// Source-compatible convenience for callers that use the default accurate OCR.
    static func screenshot(name: String?) -> DriverAction {
        .screenshot(name: name, ocr: true)
    }
}

public enum ProxyCommand: Equatable, Sendable {
    case configca(markTrusted: Bool)
    case start(interfaceName: String?, serverOnly: Bool)
    case read(filter: String?, raw: Bool, last: Int?)
    case stop(serverOnly: Bool)
    case doctor

    public var subcommand: String {
        switch self {
        case .configca: return "configca"
        case .start: return "start"
        case .read: return "read"
        case .stop: return "stop"
        case .doctor: return "doctor"
        }
    }
}

public enum SandboxFileCommand: Equatable, Sendable {
    case ls(bundleID: String, remotePath: String?, documents: Bool, udid: String?)
    case pull(bundleID: String, remotePath: String, localPath: String?, documents: Bool, udid: String?)
    case push(bundleID: String, localPath: String, remotePath: String, documents: Bool, udid: String?)
    case remove(bundleID: String, remotePath: String, recursive: Bool, documents: Bool, udid: String?)

    public var subcommand: String {
        switch self {
        case .ls: return "ls"
        case .pull: return "pull"
        case .push: return "push"
        case .remove: return "rm"
        }
    }

    public var bundleID: String {
        switch self {
        case .ls(let bundleID, _, _, _),
             .pull(let bundleID, _, _, _, _),
             .push(let bundleID, _, _, _, _),
             .remove(let bundleID, _, _, _, _):
            return bundleID
        }
    }

    public var documents: Bool {
        switch self {
        case .ls(_, _, let documents, _),
             .pull(_, _, _, let documents, _),
             .push(_, _, _, let documents, _),
             .remove(_, _, _, let documents, _):
            return documents
        }
    }

    public var udid: String? {
        switch self {
        case .ls(_, _, _, let udid),
             .pull(_, _, _, _, let udid),
             .push(_, _, _, _, let udid),
             .remove(_, _, _, _, let udid):
            return udid
        }
    }
}
