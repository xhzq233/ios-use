import Foundation
import IOSUseProtocol

public enum CLIParser {
    public static func requestsJSON(_ arguments: [String]) -> Bool {
        extractGlobalJSONFlag(arguments).1
    }

    public static func parse(_ arguments: [String]) throws -> ParsedCommand {
        try parseInvocation(arguments).command
    }

    public static func parseInvocation(_ arguments: [String]) throws -> ParsedInvocation {
        let (argumentsWithoutJSON, json) = extractGlobalJSONFlag(arguments)
        let (normalizedArguments, deviceID) = try extractGlobalDeviceFlag(
            argumentsWithoutJSON
        )
        var parser = ArgumentParser(normalizedArguments)
        guard let command = parser.consume() else {
            throw CLIParseError.missingCommand
        }

        let parsed: ParsedCommand
        switch command {
        case "du":
            try parser.requireEnd()
            parsed = .du
        case "status":
            parsed = .status(try parseStatus(&parser))
        case "config":
            parsed = .config(try parseConfig(&parser))
        case "start":
            parsed = .start(try parseStart(&parser))
        case "stop":
            try parser.requireEnd()
            parsed = .stop
        case "install":
            parsed = .install(try parseInstall(&parser))
        case "uninstall":
            parsed = .uninstall(try parseUninstall(&parser))
        case "file":
            parsed = .file(try parseFile(&parser))
        case "apps":
            var options = try parseApps(&parser)
            options.json = json
            parsed = .apps(options)
        case "ddi-mount":
            parsed = .ddiMount(try parseDDIMount(&parser))
        case "proxy":
            parsed = .proxy(try parseProxy(&parser))
        case "media":
            parsed = .mediaImport(try parseMedia(&parser))
        case "tap":
            parsed = .driver(try parseTap(&parser))
        case "longpress":
            parsed = .driver(try parseLongPress(&parser))
        case "input":
            parsed = .driver(try parseInput(&parser))
        case "swipe":
            parsed = .driver(try parseSwipe(&parser))
        case "gesture":
            parsed = .driver(try parseGesture(&parser))
        case "dom":
            parsed = .driver(try parseDom(&parser))
        case "ui-tree":
            parsed = .uiTree(try parseUITree(&parser))
        case "screenshot":
            parsed = .driver(try parseScreenshot(&parser))
        case "capture":
            parsed = .capture(try parseCapture(&parser))
        case "waitFor":
            parsed = .driver(try parseWaitFor(&parser))
        case "activateApp":
            parsed = .appLifecycle(try parseAppLifecycle(&parser, action: .activate))
        case "terminateApp":
            parsed = .appLifecycle(try parseAppLifecycle(&parser, action: .terminate))
        case "home":
            parsed = .driver(try parseHome(&parser))
        case "rotate":
            parsed = .driver(try parseRotate(&parser))
        case "open":
            parsed = .open(try parseOpen(&parser))
        case "dismissAlert":
            parsed = .driver(try parseDismissAlert(&parser))
        case "oslog":
            parsed = .oslog(try parseOSLog(&parser))
        case "debug":
            parsed = .debug(try parseDebug(&parser))
        default:
            throw CLIParseError.unknownCommand(command)
        }
        if json {
            switch parsed {
            case .du, .start, .stop, .status, .install, .uninstall, .file, .apps, .open,
                    .config, .appLifecycle, .driver, .mediaImport,
                    .debug, .uiTree:
                break
            default:
                throw CLIParseError.unknownOption("--json")
            }
        }
        return ParsedInvocation(
            command: parsed,
            json: json,
            deviceID: deviceID
        )
    }

    static func extractGlobalJSONFlag(_ arguments: [String]) -> ([String], Bool) {
        let valueOptions: Set<String> = [
            "--udid", "--path", "--name", "--pattern",
            "--flags", "--timeout", "--last", "--filter", "--interface",
            "--offset", "--offset-ratio", "--traits", "--cindex", "--duration", "--tap",
            "--label", "--content", "--delete", "--to", "--find", "--from", "--dir", "--distance",
            "--center", "--scale", "--spread", "--angle", "--radius", "--start-hold", "--hold", "--steps",
            "--match", "--fps", "--index", "--process", "--pid", "--output", "--runtime",
            "--app", "--target", "--depth", "--device", "--connection", "--device-model", "--device-chrome", "--window-mode", "--volume", "--mute", "--bundle-id", "-d", "-i"
        ]
        var normalized: [String] = []
        var json = false
        var expectsValue = false
        for argument in arguments {
            if expectsValue {
                normalized.append(argument)
                expectsValue = false
                continue
            }
            if argument == "--json" {
                json = true
                continue
            }
            normalized.append(argument)
            if valueOptions.contains(argument) {
                expectsValue = true
            }
        }
        return (normalized, json)
    }

    static func extractGlobalDeviceFlag(
        _ arguments: [String]
    ) throws -> ([String], String?) {
        let valueOptions: Set<String> = [
            "--udid", "--path", "--name", "--pattern",
            "--flags", "--timeout", "--last",
            "--filter", "--interface", "--offset", "--offset-ratio",
            "--traits", "--cindex", "--duration", "--tap", "--label",
            "--content", "--delete", "--to", "--find", "--from", "--dir",
            "--distance", "--center", "--scale", "--spread", "--angle", "--radius",
            "--start-hold", "--hold", "--steps", "--match", "--fps", "--index", "--process",
            "--pid", "--output", "--runtime", "--app", "--target",
            "--depth", "--connection", "--device-model", "--device-chrome", "--window-mode", "--volume", "--mute", "--bundle-id", "-i",
        ]
        var normalized: [String] = []
        var deviceID: String?
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            if argument == "--device" || argument == "-d" {
                guard deviceID == nil else {
                    throw CLIParseError.invalidValue(
                        "--device/-d may only be provided once"
                    )
                }
                index += 1
                guard index < arguments.count,
                      !arguments[index].isEmpty else {
                    throw CLIParseError.missingOptionValue(argument)
                }
                deviceID = arguments[index]
                index += 1
                continue
            }
            normalized.append(argument)
            if valueOptions.contains(argument), index + 1 < arguments.count {
                index += 1
                normalized.append(arguments[index])
            }
            index += 1
        }
        return (normalized, deviceID)
    }

    private static func parseStatus(_ parser: inout ArgumentParser) throws -> StatusOptions {
        var options = StatusOptions()
        while let arg = parser.consume() {
            switch arg {
            case "--verbose": options.verbose = true
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        return options
    }

    private static func parseConfig(_ parser: inout ArgumentParser) throws -> ConfigOptions {
        var options = ConfigOptions()
        while let arg = parser.consume() {
            switch arg {
            case "--udid": options.udid = try parser.value(for: arg)
            case "--list": options.list = true
            case "--simulator": options.simulator = true
            case "--verbose": options.verbose = true
            case "--mac": options.playCover = true
            case "--device-model": options.macDevice = try parser.value(for: arg)
            case "--device-chrome": options.macChrome = try parser.value(for: arg)
            case "--window-mode": options.macWindowMode = try parser.value(for: arg)
            case "--volume":
                let value = try parser.value(for: arg)
                guard !value.isEmpty, value.allSatisfy({ $0.isASCII && $0.isNumber }),
                      let volume = Int(value), (0...100).contains(volume) else {
                    throw CLIParseError.invalidValue("--volume must be an integer from 0 to 100")
                }
                options.macVolume = volume
            case "--mute":
                let value = try parser.value(for: arg)
                guard ["on", "off"].contains(value) else {
                    throw CLIParseError.invalidValue("--mute must be on or off")
                }
                options.macMute = value == "on"
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        if let value = options.macChrome, !["on", "off"].contains(value) {
            throw CLIParseError.invalidValue("--device-chrome must be on or off")
        }
        if let value = options.macWindowMode, !["fixed", "resizable"].contains(value) {
            throw CLIParseError.invalidValue("--window-mode must be fixed or resizable")
        }
        if (options.macDevice != nil || options.macChrome != nil || options.macWindowMode != nil || options.macVolume != nil || options.macMute != nil) && !options.playCover {
            throw CLIParseError.invalidValue("Mac device and window options require --mac")
        }
        if options.playCover,
           options.udid != nil
                || options.list
                || options.simulator {
            throw CLIParseError.invalidValue(
                "--mac cannot be combined with --udid, --simulator, "
                    + "or --list"
            )
        }
        return options
    }

    private static func parseStart(_ parser: inout ArgumentParser) throws -> StartOptions {
        var options = StartOptions()
        var timeoutWasProvided = false
        while let arg = parser.consume() {
            switch arg {
            case "--connection":
                guard options.connectionPath == nil else {
                    throw CLIParseError.invalidValue("--connection may only be provided once")
                }
                options.connectionPath = try parser.value(for: arg)
            case "--verbose": options.verbose = true
            case "--mac":
                guard !options.mac else {
                    throw CLIParseError.invalidValue("--mac may only be provided once")
                }
                options.mac = true
            case "--app":
                guard options.appPath == nil else {
                    throw CLIParseError.invalidValue("--app may only be provided once")
                }
                let appPath = try parser.value(for: arg)
                guard !appPath.isEmpty else {
                    throw CLIParseError.invalidValue(
                        "--app requires a non-empty App path"
                    )
                }
                options.appPath = appPath
            case "--log":
                options.log = true
            case "--timeout":
                options.timeout = try parsePositiveDurationSecondsStrict(
                    try parser.value(for: arg),
                    label: "--timeout"
                )
                timeoutWasProvided = true
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                guard options.udid == nil else {
                    throw CLIParseError.unexpectedArgument(arg)
                }
                options.udid = arg
            }
        }
        if options.connectionPath != nil {
            guard options.udid == nil, !options.mac,
                  options.appPath == nil, !options.log, !timeoutWasProvided else {
                throw CLIParseError.invalidValue("--connection cannot be combined with a UDID, --mac, --app, --log, or --timeout")
            }
            return options
        }
        if options.mac {
            guard options.udid == nil else {
                throw CLIParseError.invalidValue("a device UDID cannot be used with --mac")
            }
            guard !options.verbose else {
                throw CLIParseError.invalidValue("--verbose cannot be used with --mac")
            }
        } else if options.appPath != nil
                    || options.log
                    || timeoutWasProvided {
            throw CLIParseError.invalidValue(
                "--app, --log, and --timeout require --mac"
            )
        }
        return options
    }

    private static func parseDebug(
        _ parser: inout ArgumentParser
    ) throws -> DebugOptions {
        var stream = false
        var reset = false
        var script: String?
        while let arg = parser.consume() {
            switch arg {
            case "--stream":
                guard !stream else {
                    throw CLIParseError.invalidValue(
                        "--stream may only be provided once"
                    )
                }
                stream = true
            case "--reset":
                guard !reset else {
                    throw CLIParseError.invalidValue(
                        "--reset may only be provided once"
                    )
                }
                reset = true
            case "-":
                guard script == nil else {
                    throw CLIParseError.unexpectedArgument(arg)
                }
                script = "-"
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                guard script == nil else {
                    throw CLIParseError.unexpectedArgument(arg)
                }
                script = arg
            }
        }
        if reset {
            guard script == nil, !stream else {
                throw CLIParseError.invalidValue(
                    "--reset cannot be combined with a script or --stream"
                )
            }
        } else {
            guard let script else {
                throw CLIParseError.missingRequiredArgument("script")
            }
            if script == "-" {
                let input = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""
                guard !input.isEmpty else {
                    throw CLIParseError.invalidValue(
                        "debug stdin is empty"
                    )
                }
                return DebugOptions(script: input, stream: stream)
            }
        }
        return DebugOptions(script: script, stream: stream, reset: reset)
    }

    private static func parseUITree(
        _ parser: inout ArgumentParser
    ) throws -> UITreeOptions {
        var target: String?
        var depth = 8
        var depthWasProvided = false
        while let arg = parser.consume() {
            switch arg {
            case "--target":
                guard target == nil else {
                    throw CLIParseError.invalidValue(
                        "--target may only be provided once"
                    )
                }
                let value = try parser.value(for: arg)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else {
                    throw CLIParseError.invalidValue(
                        "--target cannot be empty"
                    )
                }
                target = value
            case "--depth":
                guard !depthWasProvided else {
                    throw CLIParseError.invalidValue(
                        "--depth may only be provided once"
                    )
                }
                depthWasProvided = true
                depth = try parseIntStrict(
                    parser.valueAllowingLeadingDash(for: arg),
                    label: arg
                )
                guard (0...20).contains(depth) else {
                    throw CLIParseError.invalidValue(
                        "--depth must be between 0 and 20"
                    )
                }
            default:
                throw CLIParseError.unknownOption(arg)
            }
        }
        return UITreeOptions(target: target, depth: depth)
    }

    private static func parseInstall(_ parser: inout ArgumentParser) throws -> AppInstallOptions {
        let ipaPath = try parser.requiredPositional("ipa")
        var udid: String?
        var verbose = false
        while let arg = parser.consume() {
            switch arg {
            case "--udid": udid = try parser.value(for: arg)
            case "--verbose": verbose = true
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                throw CLIParseError.unexpectedArgument(arg)
            }
        }
        return AppInstallOptions(ipaPath: ipaPath, udid: udid, verbose: verbose)
    }

    private static func parseUninstall(_ parser: inout ArgumentParser) throws -> AppUninstallOptions {
        let bundleID = try parser.requiredPositional("bundleId")
        var udid: String?
        var verbose = false
        while let arg = parser.consume() {
            switch arg {
            case "--udid": udid = try parser.value(for: arg)
            case "--verbose": verbose = true
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                throw CLIParseError.unexpectedArgument(arg)
            }
        }
        return AppUninstallOptions(bundleID: bundleID, udid: udid, verbose: verbose)
    }

    private static func parseApps(_ parser: inout ArgumentParser) throws -> AppsOptions {
        var udid: String?
        var includeSystem = false
        var json = false
        while let arg = parser.consume() {
            switch arg {
            case "--udid": udid = try parser.value(for: arg)
            case "--system": includeSystem = true
            case "--json": json = true
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                throw CLIParseError.unexpectedArgument(arg)
            }
        }
        return AppsOptions(udid: udid, includeSystem: includeSystem, json: json)
    }

    private static func parseDDIMount(_ parser: inout ArgumentParser) throws -> DDIMountOptions {
        var options = DDIMountOptions()
        while let arg = parser.consume() {
            switch arg {
            case "--path": options.path = try parser.value(for: arg)
            case "--udid": options.udid = try parser.value(for: arg)
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                throw CLIParseError.unexpectedArgument(arg)
            }
        }
        return options
    }

    private static func parseProxy(_ parser: inout ArgumentParser) throws -> ProxyCommand {
        let subcommand = try parser.requiredPositional("subcommand")
        switch subcommand {
        case "configca":
            var markTrusted = false
            while let arg = parser.consume() {
                switch arg {
                case "--mark-trusted": markTrusted = true
                default: throw CLIParseError.unknownOption(arg)
                }
            }
            return .configca(markTrusted: markTrusted)
        case "start":
            var interfaceName: String?
            var serverOnly = false
            while let arg = parser.consume() {
                switch arg {
                case "-i", "--interface": interfaceName = try parser.value(for: arg)
                case "--server": serverOnly = true
                default: throw CLIParseError.unknownOption(arg)
                }
            }
            return .start(interfaceName: interfaceName, serverOnly: serverOnly)
        case "read":
            var filter: String?
            var raw = false
            var last: Int?
            while let arg = parser.consume() {
                switch arg {
                case "--filter": filter = try parser.valueAllowingLeadingDash(for: arg)
                case "--raw": raw = true
                case "--last": last = try parsePositiveIntStrict(parser.value(for: arg), label: arg)
                default: throw CLIParseError.unknownOption(arg)
                }
            }
            return .read(filter: filter, raw: raw, last: last)
        case "stop":
            var serverOnly = false
            while let arg = parser.consume() {
                switch arg {
                case "--server": serverOnly = true
                default: throw CLIParseError.unknownOption(arg)
                }
            }
            return .stop(serverOnly: serverOnly)
        case "doctor":
            try parser.requireEnd()
            return .doctor
        default:
            throw CLIParseError.unknownCommand("proxy \(subcommand)")
        }
    }

    private static func parseMedia(_ parser: inout ArgumentParser) throws -> MediaImportOptions {
        let subcommand = try parser.requiredPositional("subcommand")
        guard subcommand == "import" else {
            throw CLIParseError.unknownCommand("media \(subcommand)")
        }
        let path = try parser.requiredPositional("photo-or-video")
        try parser.requireEnd()
        return MediaImportOptions(path: path)
    }

    private static func parseFile(_ parser: inout ArgumentParser) throws -> SandboxFileCommand {
        let subcommand = try parser.requiredPositional("subcommand")
        var positionals: [String] = []
        var documents = false
        var recursive = false
        var udid: String?

        while let arg = parser.consume() {
            switch arg {
            case "--documents":
                documents = true
            case "--udid":
                udid = try parser.value(for: arg)
            case "-r", "--recursive":
                guard subcommand == "rm" else {
                    throw CLIParseError.unknownOption(arg)
                }
                recursive = true
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                positionals.append(arg)
            }
        }

        func requirePositional(at index: Int, name: String) throws -> String {
            guard index < positionals.count else {
                throw CLIParseError.missingRequiredArgument(name)
            }
            return positionals[index]
        }

        switch subcommand {
        case "ls":
            let bundleID = try requirePositional(at: 0, name: "bundleId")
            guard positionals.count <= 2 else {
                throw CLIParseError.unexpectedArgument(positionals[2])
            }
            let remotePath = positionals.count == 2 ? positionals[1] : nil
            return .ls(bundleID: bundleID, remotePath: remotePath, documents: documents, udid: udid)
        case "pull":
            let bundleID = try requirePositional(at: 0, name: "bundleId")
            let remotePath = try requirePositional(at: 1, name: "remotePath")
            guard positionals.count <= 3 else {
                throw CLIParseError.unexpectedArgument(positionals[3])
            }
            let localPath = positionals.count == 3 ? positionals[2] : nil
            return .pull(bundleID: bundleID, remotePath: remotePath, localPath: localPath, documents: documents, udid: udid)
        case "push":
            let bundleID = try requirePositional(at: 0, name: "bundleId")
            let localPath = try requirePositional(at: 1, name: "localPath")
            let remotePath = try requirePositional(at: 2, name: "remotePath")
            guard positionals.count <= 3 else {
                throw CLIParseError.unexpectedArgument(positionals[3])
            }
            return .push(bundleID: bundleID, localPath: localPath, remotePath: remotePath, documents: documents, udid: udid)
        case "rm":
            let bundleID = try requirePositional(at: 0, name: "bundleId")
            let remotePath = try requirePositional(at: 1, name: "remotePath")
            guard positionals.count <= 2 else {
                throw CLIParseError.unexpectedArgument(positionals[2])
            }
            return .remove(bundleID: bundleID, remotePath: remotePath, recursive: recursive, documents: documents, udid: udid)
        default:
            throw CLIParseError.unknownCommand("file \(subcommand)")
        }
    }

    private static func parseTap(_ parser: inout ArgumentParser) throws -> DriverAction {
        guard let first = parser.consume(), !first.hasPrefix("--") else {
            throw CLIParseError.missingRequiredArgument("target")
        }
        var target = first
        if isStrictNumber(first), let second = parser.peek(), isStrictNumber(second) {
            _ = parser.consume()
            target = "\(first),\(second)"
        }
        var offset: String?
        var offsetRatio: String?
        var traits: String?
        var cindex: Int32?
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            switch arg {
            case "--offset": offset = try parser.valueAllowingLeadingDash(for: arg)
            case "--offset-ratio": offsetRatio = try parser.valueAllowingLeadingDash(for: arg)
            case "--traits": traits = try parser.value(for: arg)
            case "--cindex": cindex = try parseInt32Strict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--nodiff": noDiff = true
            case "--dom", "-D": postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                throw CLIParseError.unexpectedArgument(arg)
            }
        }
        return .tap(target: target, offset: offset, offsetRatio: offsetRatio, traits: traits, cindex: cindex, postDom: try resolvedPostDom(postDom, noDiff: noDiff))
    }

    private static func parseLongPress(_ parser: inout ArgumentParser) throws -> DriverAction {
        let target = try parser.requiredPositional("target")
        var duration: Int?
        var traits: String?
        var cindex: Int32?
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            switch arg {
            case "--duration": duration = try parseNonNegativeDurationMillisecondsStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--traits": traits = try parser.value(for: arg)
            case "--cindex": cindex = try parseInt32Strict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--nodiff": noDiff = true
            case "--dom", "-D": postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        return .longPress(target: target, duration: duration, traits: traits, cindex: cindex, postDom: try resolvedPostDom(postDom, noDiff: noDiff))
    }

    private static func parseInput(_ parser: inout ArgumentParser) throws -> DriverAction {
        var tap: String?
        var content: String?
        var delete = 0
        var hasDelete = false
        var replace = false
        var enter = false
        var traits: String?
        var cindex: Int32?
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            switch arg {
            case "--tap": tap = try parser.value(for: arg)
            case "--label": throw CLIParseError.invalidValue("input --label was replaced by --tap <target>")
            case "--content": content = try parser.valueAllowingLeadingDash(for: arg)
            case "--delete":
                hasDelete = true
                delete = try parseNonNegativeIntStrict(
                    parser.valueAllowingLeadingDash(for: arg),
                    label: arg
                )
                guard delete <= 1_048_576 else {
                    throw CLIParseError.invalidValue(
                        "\(arg) must not exceed 1048576"
                    )
                }
            case "--replace": replace = true
            case "--enter": enter = true
            case "--traits": traits = try parser.value(for: arg)
            case "--cindex": cindex = try parseInt32Strict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--nodiff": noDiff = true
            case "--dom", "-D": postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        _ = try DriverCommandExecutor.resolveInputTapTarget(tap, traits: traits, cindex: cindex)
        if replace && hasDelete {
            throw CLIParseError.invalidValue("--replace and --delete are mutually exclusive")
        }
        return .input(tap: tap, content: try require(content, option: "--content"), delete: delete, enter: enter, traits: traits, cindex: cindex, postDom: try resolvedPostDom(postDom, noDiff: noDiff), replace: replace)
    }

    private static func parseSwipe(_ parser: inout ArgumentParser) throws -> DriverAction {
        var to: String?
        var from: String?
        var find: String?
        var dir: String?
        var distance: Double?
        var traits: String?
        var cindex: Int32?
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            switch arg {
            case "--find": find = try parser.value(for: arg)
            case "--to": to = try parser.value(for: arg)
            case "--from": from = try parser.value(for: arg)
            case "--dir":
                let value = try parser.value(for: arg)
                guard IOSUseSwipeDirection(argument: value) != nil else { throw CLIParseError.invalidValue("Invalid swipe dir: \"\(value)\", expected forth, back, up, down, left, or right") }
                dir = value
            case "--distance": distance = try parseNonNegativeDoubleStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--traits": traits = try parser.value(for: arg)
            case "--cindex": cindex = try parseInt32Strict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--nodiff": noDiff = true
            case "--dom", "-D": postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        _ = try DriverCommandExecutor.resolveSwipeParams(to: to, from: from, find: find, traits: traits, cindex: cindex)
        if to != nil && (dir != nil || distance != nil) {
            throw CLIParseError.invalidValue("--to defines the gesture endpoint; use --find for scrolling to a label")
        }
        if find != nil && distance != nil {
            throw CLIParseError.invalidValue("--find cannot be combined with --distance")
        }
        return .swipe(to: to, from: from, find: find, dir: dir, distance: distance, traits: traits, cindex: cindex, postDom: try resolvedPostDom(postDom, noDiff: noDiff))
    }

    private static func parseGesture(_ parser: inout ArgumentParser) throws -> DriverAction {
        let subcommand = try parser.requiredPositional("subcommand")
        guard let kind = IOSUseGestureKind(rawValue: subcommand) else {
            throw CLIParseError.unknownCommand("gesture \(subcommand)")
        }
        var center: String?
        var from: String?
        var to: String?
        var scale: Double?
        var spread: Double?
        var angle: Double?
        var radius: Double?
        var duration: Double?
        var startHold: Double?
        var hold: Double?
        var steps: Int32?
        var traits: String?
        var cindex: Int32?
        var postDom: PostDomMode?
        var noDiff = false

        func parseBoundedPositiveDuration(_ raw: String, label: String) throws -> Double {
            let seconds = try parsePositiveDurationSecondsStrict(raw, label: label)
            guard seconds <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw CLIParseError.invalidValue(
                    "\(label) must be at most \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s; use an explicit ms or s suffix"
                )
            }
            return seconds
        }

        func parseBoundedNonNegativeDuration(_ raw: String, label: String) throws -> Double {
            let seconds = try parseNonNegativeDurationSecondsStrict(raw, label: label)
            guard seconds <= IOSUseProtocol.gestureMaximumDurationSeconds else {
                throw CLIParseError.invalidValue(
                    "\(label) must be at most \(Int(IOSUseProtocol.gestureMaximumDurationSeconds))s; use an explicit ms or s suffix"
                )
            }
            return seconds
        }

        while let arg = parser.consume() {
            switch arg {
            case "--center":
                guard kind == .pinch || kind == .rotate else {
                    throw CLIParseError.unknownOption(arg)
                }
                center = try parser.value(for: arg)
            case "--from":
                guard kind == .pan || kind == .drag else {
                    throw CLIParseError.unknownOption(arg)
                }
                from = try parser.value(for: arg)
            case "--to":
                guard kind == .pan || kind == .drag else {
                    throw CLIParseError.unknownOption(arg)
                }
                to = try parser.value(for: arg)
            case "--scale":
                guard kind == .pinch else {
                    throw CLIParseError.unknownOption(arg)
                }
                scale = try parsePositiveDoubleStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--spread":
                guard kind == .pinch || kind == .pan else {
                    throw CLIParseError.unknownOption(arg)
                }
                spread = try parsePositiveDoubleStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--angle":
                guard kind == .pinch || kind == .rotate else {
                    throw CLIParseError.unknownOption(arg)
                }
                angle = try parseDoubleStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--radius":
                guard kind == .rotate else {
                    throw CLIParseError.unknownOption(arg)
                }
                radius = try parsePositiveDoubleStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--duration":
                duration = try parseBoundedPositiveDuration(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--start-hold":
                guard kind == .drag else {
                    throw CLIParseError.unknownOption(arg)
                }
                startHold = try parseBoundedNonNegativeDuration(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--hold":
                hold = try parseBoundedNonNegativeDuration(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--steps":
                let parsed = try parsePositiveIntStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
                guard parsed <= Int(IOSUseProtocol.gestureMaximumSteps) else {
                    throw CLIParseError.invalidValue("\(arg) must be at most \(IOSUseProtocol.gestureMaximumSteps)")
                }
                steps = Int32(parsed)
            case "--traits":
                guard kind == .pinch || kind == .rotate else {
                    throw CLIParseError.unknownOption(arg)
                }
                traits = try parser.value(for: arg)
            case "--cindex":
                guard kind == .pinch || kind == .rotate else {
                    throw CLIParseError.unknownOption(arg)
                }
                cindex = try parseInt32Strict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--nodiff":
                noDiff = true
            case "--dom", "-D":
                postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                throw CLIParseError.unexpectedArgument(arg)
            }
        }

        let options = GestureOptions(
            kind: kind,
            center: center,
            from: from,
            to: to,
            scale: scale,
            spread: spread,
            angle: angle,
            radius: radius,
            duration: duration,
            startHold: startHold,
            hold: hold,
            steps: steps,
            traits: traits,
            cindex: cindex,
            postDom: try resolvedPostDom(postDom, noDiff: noDiff)
        )
        _ = try DriverCommandExecutor.resolveGestureArgs(options)
        return .gesture(options)
    }

    private static func parseDom(_ parser: inout ArgumentParser) throws -> DriverAction {
        var raw = false
        var waitQuiescence = false
        var diff: Bool?
        while let arg = parser.consume() {
            switch arg {
            case "--diff", "--nodiff":
                let requested = arg == "--diff"
                if let diff, diff != requested {
                    throw CLIParseError.invalidValue("Use only one of --diff or --nodiff")
                }
                diff = requested
            case "--raw": raw = true
            case "--wait-quiescence": waitQuiescence = true
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        if raw && (waitQuiescence || diff == true) {
            throw CLIParseError.invalidValue(
                "dom --raw cannot be combined with --wait-quiescence or --diff"
            )
        }
        let useDiff = !raw && (diff ?? true)
        return .dom(raw: raw, waitQuiescence: waitQuiescence, diff: useDiff)
    }

    private static func resolvedPostDom(_ mode: PostDomMode?, noDiff: Bool) throws -> PostDomMode? {
        guard noDiff else { return mode }
        guard let mode else {
            throw CLIParseError.invalidValue("--nodiff requires --dom or -D")
        }
        return mode.milliseconds.map(PostDomMode.afterMilliseconds) ?? .afterQuiescence
    }

    private static func parsePostDomMode(_ parser: inout ArgumentParser, option: String, existing: PostDomMode? = nil) throws -> PostDomMode {
        guard existing == nil else {
            throw CLIParseError.invalidValue("Use only one of --dom or -D")
        }
        guard let value = parser.optionalValueAllowingLeadingDash() else {
            return .diffAfterQuiescence
        }
        let milliseconds = try parseNonNegativeDurationMillisecondsStrict(value, label: option)
        guard milliseconds >= IOSUseProtocol.minimumPostDomMilliseconds else {
            throw CLIParseError.invalidValue("\(option) must be at least \(IOSUseProtocol.minimumPostDomMilliseconds)ms")
        }
        return .diffAfterMilliseconds(milliseconds)
    }

    private static func parseScreenshot(_ parser: inout ArgumentParser) throws -> DriverAction {
        var name: String?
        var ocr = false
        while let arg = parser.consume() {
            switch arg {
            case "--name": name = try parser.value(for: arg)
            case "--ocr": ocr = true
            case "--no-ocr": ocr = false
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        return .screenshot(name: name, ocr: ocr)
    }

    private static func parseCapture(_ parser: inout ArgumentParser) throws -> CaptureOptions {
        var duration = 3.0
        var fps = 10.0
        var name: String?
        var keepChangedFrames = false
        while let arg = parser.consume() {
            switch arg {
            case "--duration":
                duration = try parsePositiveDurationSecondsStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--fps":
                fps = try parsePositiveDoubleStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
                guard fps <= 10 else {
                    throw CLIParseError.invalidValue("--fps must be at most 10")
                }
            case "--name": name = try parser.value(for: arg)
            case "--keep-changed-frames": keepChangedFrames = true
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        return CaptureOptions(
            duration: duration,
            fps: fps,
            name: name,
            keepChangedFrames: keepChangedFrames
        )
    }

    private static func parseWaitFor(_ parser: inout ArgumentParser) throws -> DriverAction {
        var label: String?
        var timeout: Double?
        var traits: String?
        var cindex: Int32?
        var gone = false
        var matchMode = IOSUseWaitForMatchMode.standard
        while let arg = parser.consume() {
            switch arg {
            case "--label":
                guard label == nil else { throw CLIParseError.invalidValue("waitFor target can only be provided once") }
                label = try parser.value(for: arg)
            case "--timeout":
                timeout = try parsePositiveDurationSecondsStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
                guard timeout! <= IOSUseProtocol.waitForMaximumTimeoutSeconds else {
                    throw CLIParseError.invalidValue("--timeout must be at most \(Int(IOSUseProtocol.waitForMaximumTimeoutSeconds))s; use an explicit ms or s suffix")
                }
            case "--traits": traits = try parser.value(for: arg)
            case "--cindex": cindex = try parseInt32Strict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--gone": gone = true
            case "--match":
                let value = try parser.value(for: arg)
                switch value {
                case "contains": matchMode = .standard
                case "exact": matchMode = .exact
                case "regex": matchMode = .regex
                default: throw CLIParseError.invalidValue("--match must be contains, exact, or regex")
                }
            default:
                if arg.hasPrefix("-") {
                    throw CLIParseError.unknownOption(arg)
                }
                guard label == nil else { throw CLIParseError.unexpectedArgument(arg) }
                label = arg
            }
        }
        guard let resolvedLabel = label else {
            throw CLIParseError.missingRequiredArgument("target")
        }
        if matchMode == .regex {
            do {
                _ = try NSRegularExpression(pattern: resolvedLabel)
            } catch {
                throw CLIParseError.invalidValue("invalid waitFor regular expression: \(error.localizedDescription)")
            }
        }
        return .waitFor(
            label: resolvedLabel,
            timeout: timeout,
            traits: traits,
            cindex: cindex,
            gone: gone,
            matchMode: matchMode
        )
    }

    private static func parseHome(_ parser: inout ArgumentParser) throws -> DriverAction {
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            if arg == "--nodiff" { noDiff = true; continue }
            guard arg == "-D" || arg == "--dom" else { throw CLIParseError.unknownOption(arg) }
            postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
        }
        return .home(postDom: try resolvedPostDom(postDom, noDiff: noDiff))
    }

    private static func parseRotate(_ parser: inout ArgumentParser) throws -> DriverAction {
        var orientation: IOSUseDeviceOrientation?
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            switch arg {
            case "--to":
                let value = try parser.value(for: arg)
                guard let parsed = IOSUseDeviceOrientation(rawValue: value) else {
                    let values = IOSUseDeviceOrientation.allCases.map(\.rawValue).joined(separator: ", ")
                    throw CLIParseError.invalidValue("--to must be one of: \(values)")
                }
                orientation = parsed
            case "--nodiff": noDiff = true
            case "--dom", "-D":
                postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default:
                throw CLIParseError.unknownOption(arg)
            }
        }
        guard let orientation else {
            throw CLIParseError.missingRequiredArgument("--to")
        }
        return .rotate(orientation: orientation, postDom: try resolvedPostDom(postDom, noDiff: noDiff))
    }

    private static func parseOpen(_ parser: inout ArgumentParser) throws -> OpenURLOptions {
        let url = try parser.requiredPositional("url")
        var bundleID: String?
        var session = SessionOptions()
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            if arg == "--nodiff" {
                noDiff = true
            } else if arg == "--dom" || arg == "-D" {
                postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            } else if arg == "--bundle-id" {
                let value = try parser.value(for: arg)
                guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw CLIParseError.invalidValue("--bundle-id requires a nonempty App bundle ID")
                }
                bundleID = value
            } else {
                try parseSession(arg, parser: &parser, session: &session)
            }
        }
        var options = OpenURLOptions(url: url, bundleID: bundleID, session: session)
        options.postDom = try resolvedPostDom(postDom, noDiff: noDiff)
        return options
    }

    private static func parseAppLifecycle(_ parser: inout ArgumentParser, action: AppLifecycleOptions.Action) throws -> AppLifecycleOptions {
        let bundleID = try parser.requiredPositional("bundleId")
        var session = SessionOptions()
        var terminateExisting = false
        var log = false
        var postDom: PostDomMode?
        var noDiff = false
        while let arg = parser.consume() {
            switch arg {
            case "--terminateExisting":
                guard action == .activate else { throw CLIParseError.unknownOption(arg) }
                terminateExisting = true
            case "--log":
                guard action == .activate else { throw CLIParseError.unknownOption(arg) }
                log = true
            case "--nodiff": noDiff = true
            case "--dom", "-D":
                postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            default:
                try parseSession(arg, parser: &parser, session: &session)
            }
        }
        if log && !terminateExisting {
            throw CLIParseError.invalidValue("activateApp --log requires --terminateExisting so the app starts with a fresh stdio pipe")
        }
        var options = AppLifecycleOptions(
            action: action,
            bundleID: bundleID,
            session: session,
            terminateExisting: terminateExisting,
            log: log
        )
        options.postDom = try resolvedPostDom(postDom, noDiff: noDiff)
        return options
    }

    private static func parseDismissAlert(_ parser: inout ArgumentParser) throws -> DriverAction {
        var selection: AlertSelectionOption?
        var scope: AlertScopeOption?
        var wait: Double?
        var postDom: PostDomMode?
        var noDiff = false

        func select(_ value: AlertSelectionOption) throws {
            guard selection == nil else {
                throw CLIParseError.invalidValue(
                    "--index, --label, --primary, and --only-button are mutually exclusive"
                )
            }
            selection = value
        }

        while let arg = parser.consume() {
            switch arg {
            case "--index":
                try select(.index(try parseNonNegativeIntStrict(
                    parser.valueAllowingLeadingDash(for: arg),
                    label: arg
                )))
            case "--label":
                let label = try parser.valueAllowingLeadingDash(for: arg)
                guard !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw CLIParseError.invalidValue("--label must not be empty")
                }
                try select(.label(label))
            case "--primary":
                try select(.visualPrimary)
            case "--only-button":
                try select(.onlyButton)
            case "--nodiff": noDiff = true
            case "--dom", "-D":
                postDom = try parsePostDomMode(&parser, option: arg, existing: postDom)
            case "--scope":
                guard scope == nil else {
                    throw CLIParseError.invalidValue("--scope can only be provided once")
                }
                let value = try parser.value(for: arg)
                guard let parsed = AlertScopeOption(rawValue: value) else {
                    throw CLIParseError.invalidValue(
                        "--scope must be one of: springboard, app, any"
                    )
                }
                scope = parsed
            case "--wait":
                guard wait == nil else {
                    throw CLIParseError.invalidValue("--wait can only be provided once")
                }
                let value = try parseNonNegativeDurationSecondsStrict(
                    parser.valueAllowingLeadingDash(for: arg),
                    label: arg
                )
                guard value <= IOSUseProtocol.alertWaitMaximumTimeoutSeconds else {
                    throw CLIParseError.invalidValue(
                        "--wait must be at most \(IOSUseProtocol.alertWaitMaximumTimeoutSeconds)s"
                    )
                }
                wait = value
            default: throw CLIParseError.unknownOption(arg)
            }
        }
        var options = DismissAlertOptions(
            selection: selection ?? .onlyButton,
            scope: scope ?? .any,
            wait: wait ?? 0
        )
        options.postDom = try resolvedPostDom(postDom, noDiff: noDiff)
        return .dismissAlert(options)
    }

    private static func parseOSLog(_ parser: inout ArgumentParser) throws -> OSLogOptions {
        var pattern: String?
        var flags: String?
        var timeout: Double?
        var process: String?
        var pid: Int?
        var session = SessionOptions()
        while let arg = parser.consume() {
            switch arg {
            case "--pattern": pattern = try parser.valueAllowingLeadingDash(for: arg)
            case "--flags": flags = try parser.value(for: arg)
            case "--timeout": timeout = try parsePositiveDurationSecondsStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            case "--process":
                guard process == nil else { throw CLIParseError.invalidValue("--process can only be provided once") }
                guard pid == nil else { throw CLIParseError.invalidValue("--process and --pid are mutually exclusive") }
                process = try parser.value(for: arg)
            case "--pid":
                guard pid == nil else { throw CLIParseError.invalidValue("--pid can only be provided once") }
                guard process == nil else { throw CLIParseError.invalidValue("--process and --pid are mutually exclusive") }
                pid = try parseNonNegativeIntStrict(parser.valueAllowingLeadingDash(for: arg), label: arg)
            default: try parseSession(arg, parser: &parser, session: &session)
            }
        }
        return OSLogOptions(pattern: pattern, flags: flags, timeout: timeout, source: .init(process: process, pid: pid), session: session)
    }

    private static func parseSession(_ arg: String, parser: inout ArgumentParser, session: inout SessionOptions) throws {
        switch arg {
        case "--udid": session.udid = try parser.value(for: arg)
        case "--verbose": session.verbose = true
        default: throw CLIParseError.unknownOption(arg)
        }
    }

    private static func require(_ value: String?, option: String) throws -> String {
        guard let value else { throw CLIParseError.missingRequiredOption(option) }
        return value
    }

    private static func parseIntStrict(_ value: String, label: String) throws -> Int {
        guard value.range(of: #"^[+-]?\d+$"#, options: .regularExpression) != nil, let intValue = Int(value) else {
            throw CLIParseError.invalidValue("Invalid integer: \"\(value)\"")
        }
        return intValue
    }

    private static func parseInt32Strict(_ value: String, label: String) throws -> Int32 {
        let parsed = try parseIntStrict(value, label: label)
        guard parsed >= Int(Int32.min), parsed <= Int(Int32.max) else {
            throw CLIParseError.invalidValue("\(label) is out of Int32 range")
        }
        return Int32(parsed)
    }

    private static func parseDoubleStrict(_ value: String, label: String) throws -> Double {
        guard value.range(of: #"^[+-]?(?:\d+(?:\.\d+)?|\.\d+)$"#, options: .regularExpression) != nil, let doubleValue = Double(value), doubleValue.isFinite else {
            throw CLIParseError.invalidValue("Invalid number: \"\(value)\"")
        }
        return doubleValue
    }

    private static func isStrictNumber(_ value: String) -> Bool {
        (try? parseDoubleStrict(value, label: "coordinate")) != nil
    }

    private static func parseNonNegativeIntStrict(_ value: String, label: String) throws -> Int {
        let parsed = try parseIntStrict(value, label: label)
        guard parsed >= 0 else {
            throw CLIParseError.invalidValue("\(label) must be non-negative")
        }
        return parsed
    }

    private static func parsePositiveIntStrict(_ value: String, label: String) throws -> Int {
        let parsed = try parseIntStrict(value, label: label)
        guard parsed > 0 else {
            throw CLIParseError.invalidValue("\(label) must be greater than 0")
        }
        return parsed
    }

    private static func parseNonNegativeDoubleStrict(_ value: String, label: String) throws -> Double {
        let parsed = try parseDoubleStrict(value, label: label)
        guard parsed >= 0 else {
            throw CLIParseError.invalidValue("\(label) must be non-negative")
        }
        return parsed
    }

    private static func parsePositiveDoubleStrict(_ value: String, label: String) throws -> Double {
        let parsed = try parseDoubleStrict(value, label: label)
        guard parsed > 0 else {
            throw CLIParseError.invalidValue("\(label) must be greater than 0")
        }
        return parsed
    }

    private enum BareDurationUnit {
        case seconds
        case milliseconds
    }

    private static func parseDurationSecondsStrict(
        _ value: String,
        label: String,
        bareUnit: BareDurationUnit = .seconds
    ) throws -> Double {
        let lowercased = value.lowercased()
        let number: String
        let unit: BareDurationUnit
        if lowercased.hasSuffix("ms") {
            number = String(lowercased.dropLast(2))
            unit = .milliseconds
        } else if lowercased.hasSuffix("s") {
            number = String(lowercased.dropLast())
            unit = .seconds
        } else {
            number = value
            unit = bareUnit
        }
        let parsed = try parseDoubleStrict(number, label: label)
        return unit == .milliseconds ? parsed / IOSUseProtocol.millisecondsPerSecond : parsed
    }

    private static func parseNonNegativeDurationSecondsStrict(_ value: String, label: String) throws -> Double {
        let parsed = try parseDurationSecondsStrict(value, label: label)
        guard parsed >= 0 else {
            throw CLIParseError.invalidValue("\(label) must be non-negative")
        }
        return parsed
    }

    private static func parsePositiveDurationSecondsStrict(_ value: String, label: String) throws -> Double {
        let parsed = try parseDurationSecondsStrict(value, label: label)
        guard parsed > 0 else {
            throw CLIParseError.invalidValue("\(label) must be greater than 0")
        }
        return parsed
    }

    private static func parseNonNegativeDurationMillisecondsStrict(_ value: String, label: String) throws -> Int {
        let seconds = try parseDurationSecondsStrict(value, label: label, bareUnit: .milliseconds)
        guard seconds >= 0 else {
            throw CLIParseError.invalidValue("\(label) must be non-negative")
        }
        let milliseconds = seconds * IOSUseProtocol.millisecondsPerSecond
        let roundedMilliseconds = milliseconds.rounded()
        guard milliseconds <= Double(Int.max), abs(milliseconds - roundedMilliseconds) < 0.000_001 else {
            throw CLIParseError.invalidValue("\(label) must resolve to a whole number of milliseconds")
        }
        return Int(roundedMilliseconds)
    }

}

public enum CLIParseError: Error, Equatable, CustomStringConvertible, Sendable {
    case missingCommand
    case unknownCommand(String)
    case unknownOption(String)
    case missingRequiredOption(String)
    case missingRequiredArgument(String)
    case missingOptionValue(String)
    case unexpectedArgument(String)
    case invalidValue(String)

    public var description: String {
        switch self {
        case .missingCommand:
            return "missing command"
        case .unknownCommand(let command):
            return "unknown command '\(command)'"
        case .unknownOption(let option):
            return "unknown option '\(option)'"
        case .missingRequiredOption(let option):
            return "required option '\(option)' not specified"
        case .missingRequiredArgument(let argument):
            return "missing required argument '\(argument)'"
        case .missingOptionValue(let option):
            return "option '\(option)' argument missing"
        case .unexpectedArgument(let argument):
            return "unexpected argument '\(argument)'"
        case .invalidValue(let message):
            return message
        }
    }
}

struct ArgumentParser {
    private static let inlineValuePrefix = "\u{0}inline:"
    private let arguments: [String]
    private var index = 0

    init(_ arguments: [String]) {
        self.arguments = Self.expandInlineLongOptions(arguments)
    }

    mutating func consume() -> String? {
        guard index < arguments.count else { return nil }
        let value = arguments[index]
        index += 1
        return value
    }

    func peek() -> String? {
        guard index < arguments.count else { return nil }
        return arguments[index]
    }

    mutating func requiredPositional(_ name: String) throws -> String {
        guard let value = consume(), !value.hasPrefix("-") else {
            throw CLIParseError.missingRequiredArgument(name)
        }
        return value
    }

    mutating func value(for option: String) throws -> String {
        guard let value = consume(), !value.hasPrefix("-") else {
            throw CLIParseError.missingOptionValue(option)
        }
        return Self.stripInlinePrefix(value)
    }

    mutating func valueAllowingLeadingDash(for option: String) throws -> String {
        guard let value = consume() else {
            throw CLIParseError.missingOptionValue(option)
        }
        return Self.stripInlinePrefix(value)
    }

    mutating func optionalValueAllowingLeadingDash() -> String? {
        guard index < arguments.count else { return nil }
        let value = arguments[index]
        if value.hasPrefix("--"), !value.hasPrefix(Self.inlineValuePrefix) {
            return nil
        }
        index += 1
        return Self.stripInlinePrefix(value)
    }

    mutating func requireEnd() throws {
        if let arg = consume() {
            if arg.hasPrefix("-") {
                throw CLIParseError.unknownOption(arg)
            }
            throw CLIParseError.unexpectedArgument(arg)
        }
    }

    private static func expandInlineLongOptions(_ arguments: [String]) -> [String] {
        var expanded: [String] = []
        for argument in arguments {
            guard argument.hasPrefix("--"),
                  argument != "--",
                  let equals = argument.firstIndex(of: "=") else {
                expanded.append(argument)
                continue
            }
            let option = String(argument[..<equals])
            let value = String(argument[argument.index(after: equals)...])
            guard option.count > 2 else {
                expanded.append(argument)
                continue
            }
            expanded.append(option)
            expanded.append(inlineValuePrefix + value)
        }
        return expanded
    }

    private static func stripInlinePrefix(_ value: String) -> String {
        value.hasPrefix(inlineValuePrefix) ? String(value.dropFirst(inlineValuePrefix.count)) : value
    }
}
