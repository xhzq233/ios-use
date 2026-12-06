import XCTest
import IOSUseCLI

final class CLIParserTests: XCTestCase {
    func testSwipeSeparatesDragEndpointsFromFindTargets() throws {
        for from in ["Start", "100,400"] {
            for to in ["End", "100,200"] {
                XCTAssertEqual(
                    try CLIParser.parse(["swipe", "--from", from, "--to", to, "-D"]),
                    .driver(.swipe(to: to, from: from, dir: nil, distance: nil, traits: nil, cindex: nil, postDom: .diffAfterQuiescence))
                )
            }
            XCTAssertEqual(
                try CLIParser.parse(["swipe", "--from", from, "--find", "End", "-D"]),
                .driver(.swipe(to: nil, from: from, find: "End", dir: nil, distance: nil, traits: nil, cindex: nil, postDom: .diffAfterQuiescence))
            )
        }
        for arguments in [
            ["--to", "End"], ["--find", "End"],
            ["--from", "Start", "--to", "End", "--find", "End"],
            ["--from", "Start", "--find", "100,200"],
            ["--from", "Start", "--to", "End", "--dir", "forth"],
            ["--from", "Start", "--to", "End", "--distance", "100"],
            ["--from", "Start", "--find", "End", "--distance", "100"]
        ] {
            XCTAssertThrowsError(try CLIParser.parse(["swipe"] + arguments))
        }
    }

    func testDefaultObservationsAndExplicitFullAcrossMutationEntrypoints() throws {
        let commands = [["tap", "Continue"], ["longpress", "Item"], ["input", "--content", "--nodiff"],
                        ["swipe", "--dir", "forth"], ["rotate", "--to", "portrait"], ["home"],
                        ["dismissAlert"], ["activateApp", "com.example.app"],
                        ["terminateApp", "com.example.app"], ["open", "example://page"]]
        for command in commands {
            for duration in [[], ["300ms"]] {
                let short = try CLIParser.parse(command + ["-D"] + duration)
                XCTAssertEqual(short, try CLIParser.parse(command + ["--dom"] + duration))
                let full = try CLIParser.parse(command + ["--dom"] + duration + ["--nodiff"])
                XCTAssertNotEqual(short, full)
                XCTAssertEqual(full, try CLIParser.parse(command + ["--nodiff", "-D"] + duration))
            }
            XCTAssertThrowsError(try CLIParser.parse(command + ["--nodiff"]))
        }
        XCTAssertEqual(try CLIParser.parse(["dom"]), .driver(.dom(raw: false, waitQuiescence: false, diff: true)))
        XCTAssertEqual(try CLIParser.parse(["dom", "--nodiff", "--json"]), .driver(.dom(raw: false, waitQuiescence: false, diff: false)))
        XCTAssertEqual(try CLIParser.parse(["tap", "Continue", "--nodiff", "-D", "300ms"]),
                       .driver(.tap(target: "Continue", offset: nil, offsetRatio: nil, traits: nil, cindex: nil, postDom: .afterMilliseconds(300))))
        XCTAssertThrowsError(try CLIParser.parse(["dom", "--diff", "--nodiff"]))
    }

    func testDiffObservationOptionsAndConflicts() throws {
        XCTAssertEqual(try CLIParser.parse(["dom", "--diff"]),
                       .driver(.dom(raw: false, waitQuiescence: false, diff: true)))
        XCTAssertEqual(try CLIParser.parse(["tap", "Continue", "-D"]),
                       .driver(.tap(target: "Continue", offset: nil, offsetRatio: nil, traits: nil, cindex: nil, postDom: .diffAfterQuiescence)))
        XCTAssertEqual(try CLIParser.parse(["home", "-D", "0.2s"]),
                       .driver(.home(postDom: .diffAfterMilliseconds(200))))
        for arguments in [["dom", "--raw", "--diff"], ["tap", "Continue", "--dom", "-D"],
                          ["tap", "Continue", "-D", "--dom"], ["input", "--content", "test", "-D", "99ms"],
                          ["activateApp", "example", "--no-wait", "-D"], ["open", "example://", "-D", "--dom"]] {
            XCTAssertThrowsError(try CLIParser.parse(arguments))
        }
        guard case .open(let options) = try CLIParser.parse(["open", "example://", "-D", "250"]) else { return XCTFail("Expected open") }
        XCTAssertEqual(options.postDom, .diffAfterMilliseconds(250))
    }

    func testParsesDeviceAndConfigCommands() throws {
        XCTAssertEqual(
            try CLIParser.parse(["status", "--verbose"]),
            .status(StatusOptions(verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["config", "--simulator", "--udid", "SIM-1", "--verbose"]),
            .config(ConfigOptions(udid: "SIM-1", list: false, simulator: true, verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["config", "--list"]),
            .config(ConfigOptions(list: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["start", "SIM-1", "--verbose"]),
            .start(StartOptions(udid: "SIM-1", verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["start"]),
            .start(StartOptions())
        )

        XCTAssertEqual(
            try CLIParser.parse(["start", "--verbose"]),
            .start(StartOptions(verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["install", "app.ipa", "--udid", "REAL-1", "--verbose"]),
            .install(AppInstallOptions(ipaPath: "app.ipa", udid: "REAL-1", verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["install", "app.ipa", "--verbose"]),
            .install(AppInstallOptions(ipaPath: "app.ipa", verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["install", "Demo.app", "--udid", "REAL-1"]),
            .install(AppInstallOptions(ipaPath: "Demo.app", udid: "REAL-1"))
        )

        XCTAssertEqual(
            try CLIParser.parse(["uninstall", "com.example.app", "--udid", "REAL-1", "--verbose"]),
            .uninstall(AppUninstallOptions(bundleID: "com.example.app", udid: "REAL-1", verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["uninstall", "com.example.app", "--verbose"]),
            .uninstall(AppUninstallOptions(bundleID: "com.example.app", verbose: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["apps", "--udid", "REAL-1", "--system", "--json"]),
            .apps(AppsOptions(udid: "REAL-1", includeSystem: true, json: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["apps", "--system", "--json"]),
            .apps(AppsOptions(includeSystem: true, json: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["ddi-mount", "--udid", "REAL-1", "--path", "/Library/Developer/DeveloperDiskImages/iOS_DDI/Restore"]),
            .ddiMount(DDIMountOptions(path: "/Library/Developer/DeveloperDiskImages/iOS_DDI/Restore", udid: "REAL-1"))
        )

        XCTAssertEqual(
            try CLIParser.parse(["ddi-mount"]),
            .ddiMount(DDIMountOptions())
        )
    }

    func testParsesMacStartWithExplicitAppOrCurrentSlot()
        throws
    {
        XCTAssertEqual(
            try CLIParser.parse([
                "start",
                "--mac",
                "--app",
                "/fixtures/Demo.app",
            ]),
            .start(
                StartOptions(
                    mac: true,
                    appPath: "/fixtures/Demo.app"
                )
            )
        )
        XCTAssertEqual(
            try CLIParser.parse([
                "start",
                "--mac",
                "--log",
                "--timeout",
                "800ms",
            ]),
            .start(
                StartOptions(
                    mac: true,
                    log: true,
                    timeout: 0.8
                )
            )
        )
    }

    func testParsesExplicitMacSignerConfiguration() throws {
        XCTAssertEqual(
            try CLIParser.parse(["config", "--mac"]),
            .config(ConfigOptions(playCover: true))
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "--json",
                "config",
                "--mac",
                "--verbose",
            ]),
            ParsedInvocation(
                command: .config(
                    ConfigOptions(
                        verbose: true,
                        playCover: true
                    )
                ),
                json: true
            )
        )
    }

    func testParsesMacUITreeOptionsAndGlobalJSON() throws {
        XCTAssertEqual(
            try CLIParser.parse(["ui-tree"]),
            .uiTree(UITreeOptions())
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "ui-tree",
                "--target",
                "导入照片",
                "--depth",
                "12",
                "--json",
            ]),
            ParsedInvocation(
                command: .uiTree(
                    UITreeOptions(target: "导入照片", depth: 12)
                ),
                json: true
            )
        )
    }

    func testRejectsInvalidMacUITreeOptions() {
        let invalidCases: [([String], CLIParseError)] = [
            (
                ["ui-tree", "--depth", "-1"],
                .invalidValue("--depth must be between 0 and 20")
            ),
            (
                ["ui-tree", "--depth", "21"],
                .invalidValue("--depth must be between 0 and 20")
            ),
            (
                ["ui-tree", "--target", "   "],
                .invalidValue("--target cannot be empty")
            ),
            (
                ["ui-tree", "unexpected"],
                .unknownOption("unexpected")
            ),
        ]
        for (arguments, expected) in invalidCases {
            XCTAssertThrowsError(try CLIParser.parse(arguments)) { error in
                XCTAssertEqual(error as? CLIParseError, expected)
            }
        }
    }

    func testRejectsMacSignerConfigurationMixedWithDeviceOptions() {
        let conflictingArguments: [[String]] = [
            ["--udid", "REAL-1"],
            ["--simulator"],
            ["--list"],
        ]

        for arguments in conflictingArguments {
            XCTAssertThrowsError(
                try CLIParser.parse(
                    ["config", "--mac"] + arguments
                ),
                arguments.joined(separator: " ")
            ) { error in
                XCTAssertEqual(
                    error as? CLIParseError,
                    .invalidValue(
                        "--mac cannot be combined with --udid, "
                            + "--simulator, or --list"
                    )
                )
            }
        }

        for option in ["--apple-id", "--password"] {
            XCTAssertThrowsError(
                try CLIParser.parse(["config", option, "secret"])
            ) { error in
                XCTAssertEqual(
                    error as? CLIParseError,
                    .unknownOption(option)
                )
            }
        }
    }

    func testRejectsInvalidMacStartArguments() {
        XCTAssertThrowsError(
            try CLIParser.parse(["config", "--playcover"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .unknownOption("--playcover")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["playcover"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .unknownCommand("playcover")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--playcover"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .unknownOption("--playcover")
            )
        }
        for command in ["status", "stop"] {
            XCTAssertThrowsError(
                try CLIParser.parse([command, "--mac"])
            ) { error in
                XCTAssertEqual(
                    error as? CLIParseError,
                    .unknownOption("--mac")
                )
            }
        }
        XCTAssertEqual(
            try CLIParser.parse([
                "start", "--mac", "--timeout", "61s",
            ]),
            .start(StartOptions(mac: true, timeout: 61))
        )
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "SIM-1", "--mac"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("a device UDID cannot be used with --mac")
            )
        }
        XCTAssertEqual(
            try CLIParser.parse(["start", "--mac"]),
            .start(StartOptions(mac: true))
        )
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--mac", "--app", ""])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--app requires a non-empty App path")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse([
                "start",
                "--mac",
                "--app",
                "/work/Demo.app",
                "--reuse",
            ])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .unknownOption("--reuse")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--app", "/work/Demo.app"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--app, --log, and --timeout require --mac")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--reuse"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .unknownOption("--reuse")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--log"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--app, --log, and --timeout require --mac")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--timeout", "1s"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--app, --log, and --timeout require --mac")
            )
        }
        XCTAssertThrowsError(
            try CLIParser.parse(["start", "--mac", "--verbose"])
        ) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--verbose cannot be used with --mac")
            )
        }
        for arguments in [
            ["start", "--mac", "--app", "/work/Demo.app", "--frida"],
            ["start", "--mac", "--frida"],
        ] {
            XCTAssertThrowsError(try CLIParser.parse(arguments)) { error in
                XCTAssertEqual(
                    error as? CLIParseError,
                    .unknownOption("--frida")
                )
            }
        }
    }

    func testRejectsDuplicateMacStartSelectors() {
        let duplicateArguments: [([String], CLIParseError)] = [
            (
                ["start", "--mac", "--mac"],
                .invalidValue("--mac may only be provided once")
            ),
            (
                [
                    "start",
                    "--mac",
                    "--app",
                    "/work/A.app",
                    "--app",
                    "/work/B.app",
                ],
                .invalidValue("--app may only be provided once")
            ),
        ]

        for (arguments, expectedError) in duplicateArguments {
            XCTAssertThrowsError(try CLIParser.parse(arguments)) { error in
                XCTAssertEqual(error as? CLIParseError, expectedError)
            }
        }
    }

    func testRemoteStartRejectsLegacyAndLocalSelectors() throws {
        let invocation = try CLIParser.parseInvocation([
            "start", "--connection", "device-connection.json", "-d", "phone", "--verbose", "--json"
        ])
        var options = StartOptions(verbose: true)
        options.connectionPath = "device-connection.json"
        XCTAssertEqual(invocation, ParsedInvocation(command: .start(options), json: true, deviceID: "phone"))
        for local in [["test-udid"], ["--mac"], ["--app", "Example.app"],
                      ["--log"], ["--timeout", "1s"], ["--connection", "another.json"]] {
            XCTAssertThrowsError(try CLIParser.parse(["start", "--connection", "device-connection.json"] + local))
        }
        for arguments in [["attach"], ["detach"], ["start", "--host", "localhost"],
                          ["start", "--port", "8102"]] {
            XCTAssertThrowsError(try CLIParser.parse(arguments))
        }
    }

    func testParsesDriverReadCommands() throws {
        XCTAssertEqual(
            try CLIParser.parse(["dom", "--wait-quiescence"]),
            .driver(.dom(raw: false, waitQuiescence: true, diff: true))
        )

        for arguments in [["dom", "--fresh"], ["dom", "--fresh", "--wait-quiescence"], ["dom", "--raw", "--fresh"]] {
            XCTAssertThrowsError(try CLIParser.parse(arguments)) { error in
                XCTAssertEqual(error as? CLIParseError, .unknownOption("--fresh"))
            }
        }

        XCTAssertEqual(
            try CLIParser.parse(["waitFor", "--label", "Ready", "--timeout", "1.5", "--traits", "Text", "--cindex", "0"]),
            .driver(.waitFor(label: "Ready", timeout: 1.5, traits: "Text", cindex: 0))
        )

        XCTAssertEqual(
            try CLIParser.parse(["waitFor", "--label", "Ready", "--gone"]),
            .driver(.waitFor(label: "Ready", timeout: nil, traits: nil, cindex: nil, gone: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["waitFor", "优化身形线条中", "--match", "contains", "--gone", "--timeout", "55s"]),
            .driver(.waitFor(label: "优化身形线条中", timeout: 55, traits: nil, cindex: nil, gone: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["waitFor", #"优化身形线条中.*\d+%"#, "--match", "regex", "--timeout", "800ms"]),
            .driver(.waitFor(
                label: #"优化身形线条中.*\d+%"#,
                timeout: 0.8,
                traits: nil,
                cindex: nil,
                gone: false,
                matchMode: .regex
            ))
        )

        XCTAssertEqual(
            try CLIParser.parse(["screenshot", "--name", "home"]),
            .driver(.screenshot(name: "home", ocr: false))
        )

        XCTAssertEqual(
            try CLIParser.parse(["screenshot", "--ocr"]),
            .driver(.screenshot(name: nil, ocr: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["screenshot", "--name", "pixels", "--no-ocr"]),
            .driver(.screenshot(name: "pixels", ocr: false))
        )

        XCTAssertEqual(
            try CLIParser.parse(["capture", "--fps", "5", "--duration", "1.5", "--name", "pose", "--keep-changed-frames"]),
            .capture(CaptureOptions(duration: 1.5, fps: 5, name: "pose", keepChangedFrames: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["capture", "--duration", "1500ms"]),
            .capture(CaptureOptions(duration: 1.5, fps: 10))
        )

        XCTAssertEqual(
            try CLIParser.parse(["capture"]),
            .capture(CaptureOptions(duration: 3, fps: 10))
        )

        XCTAssertThrowsError(try CLIParser.parse(["capture", "--fps", "11"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--fps must be at most 10"))
        }
    }

    func testParsesDriverMutationCommands() throws {
        XCTAssertEqual(
            try CLIParser.parse(["tap", "General", "--offset", "1,2", "--offset-ratio", ".5,.25", "--traits", "Cell", "--cindex", "2"]),
            .driver(.tap(target: "General", offset: "1,2", offsetRatio: ".5,.25", traits: "Cell", cindex: 2, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["tap", "67", "269", "--dom"]),
            .driver(.tap(target: "67,269", offset: nil, offsetRatio: nil, traits: nil, cindex: nil, postDom: .diffAfterQuiescence))
        )

        XCTAssertEqual(
            try CLIParser.parse(["tap", "-1.5", "269"]),
            .driver(.tap(target: "-1.5,269", offset: nil, offsetRatio: nil, traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["longpress", "General", "--duration", "500", "--traits", "Icon", "--cindex", "-2"]),
            .driver(.longPress(target: "General", duration: 500, traits: "Icon", cindex: -2, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["longpress", "General", "--duration", "0.8s"]),
            .driver(.longPress(target: "General", duration: 800, traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["input", "--tap", "First name", "--content", "Alpha", "--traits", "Input", "--cindex", "0"]),
            .driver(.input(tap: "First name", content: "Alpha", delete: 0, enter: false, traits: "Input", cindex: 0, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["input", "--tap", "First name", "--content", "Alpha", "--delete", "2", "--enter"]),
            .driver(.input(tap: "First name", content: "Alpha", delete: 2, enter: true, traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["swipe", "--find", "General", "--from", "Settings", "--dir", "forth", "--traits", "Cell", "--cindex", "-1"]),
            .driver(.swipe(to: nil, from: "Settings", find: "General", dir: "forth", distance: nil, traits: "Cell", cindex: -1, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["tap", "General", "--dom"]),
            .driver(.tap(target: "General", offset: nil, offsetRatio: nil, traits: nil, cindex: nil, postDom: .diffAfterQuiescence))
        )

        XCTAssertEqual(
            try CLIParser.parse(["longpress", "General", "--dom", "100"]),
            .driver(.longPress(target: "General", duration: nil, traits: nil, cindex: nil, postDom: .diffAfterMilliseconds(100)))
        )

        XCTAssertEqual(
            try CLIParser.parse(["longpress", "General", "--dom", "0.2s"]),
            .driver(.longPress(target: "General", duration: nil, traits: nil, cindex: nil, postDom: .diffAfterMilliseconds(200)))
        )

        XCTAssertEqual(
            try CLIParser.parse(["input", "--tap", "First name", "--content", "Alpha", "--dom=300"]),
            .driver(.input(tap: "First name", content: "Alpha", delete: 0, enter: false, traits: nil, cindex: nil, postDom: .diffAfterMilliseconds(300)))
        )

        XCTAssertEqual(
            try CLIParser.parse(["input", "--content", "Alpha"]),
            .driver(.input(tap: nil, content: "Alpha", delete: 0, enter: false, traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["input", "--content", "Alpha", "--delete", "3", "--enter"]),
            .driver(.input(tap: nil, content: "Alpha", delete: 3, enter: true, traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["dismissAlert"]),
            .driver(.dismissAlert(DismissAlertOptions()))
        )

        XCTAssertEqual(
            try CLIParser.parse(["swipe", "--dir", "forth", "--distance", "200", "--dom"]),
            .driver(.swipe(to: nil, from: nil, dir: "forth", distance: 200, traits: nil, cindex: nil, postDom: .diffAfterQuiescence))
        )
    }

    func testInputReplaceAcceptsEmptyContentAndRejectsDeleteInEitherOrder() throws {
        XCTAssertEqual(
            try CLIParser.parse(["input", "--tap", "Search", "--replace", "--content", ""]),
            .driver(.input(tap: "Search", content: "", delete: 0, enter: false,
                           traits: nil, cindex: nil, postDom: nil, replace: true))
        )
        for options in [["--replace", "--delete", "0"], ["--delete", "2", "--replace"]] {
            XCTAssertThrowsError(try CLIParser.parse(["input", "--content", "x"] + options))
        }
    }

    func testInputDeleteRejectsValuesOutsideWireRange() {
        XCTAssertThrowsError(
            try CLIParser.parse([
                "input",
                "--content",
                "x",
                "--delete",
                "1048577",
            ])
        ) { error in
            XCTAssertTrue(
                String(describing: error).contains(
                    "--delete must not exceed 1048576"
                )
            )
        }
    }

    func testParsesAppAndUtilityDriverCommands() throws {
        XCTAssertEqual(
            try CLIParser.parse(["activateApp", "com.apple.Preferences"]),
            .appLifecycle(AppLifecycleOptions(action: .activate, bundleID: "com.apple.Preferences"))
        )

        XCTAssertEqual(
            try CLIParser.parse(["activateApp", "com.apple.Preferences", "--terminateExisting", "--log", "--udid", "REAL-1"]),
            .appLifecycle(AppLifecycleOptions(
                action: .activate,
                bundleID: "com.apple.Preferences",
                session: SessionOptions(udid: "REAL-1"),
                terminateExisting: true,
                log: true
            ))
        )

        var activation = AppLifecycleOptions(action: .activate, bundleID: "com.apple.Preferences", session: SessionOptions(udid: "REAL-1"))
        activation.postDom = .diffAfterQuiescence
        XCTAssertEqual(try CLIParser.parse(["activateApp", "com.apple.Preferences", "--dom", "--udid", "REAL-1"]), .appLifecycle(activation))

        XCTAssertThrowsError(try CLIParser.parse(["activateApp", "com.apple.Preferences", "--no-wait"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--no-wait"))
        }

        XCTAssertEqual(
            try CLIParser.parse(["terminateApp", "com.apple.Preferences", "--udid", "REAL-1"]),
            .appLifecycle(AppLifecycleOptions(action: .terminate, bundleID: "com.apple.Preferences", session: SessionOptions(udid: "REAL-1")))
        )

        XCTAssertEqual(
            try CLIParser.parse(["open", "https://example.com"]),
            .open(OpenURLOptions(url: "https://example.com"))
        )

        var open = OpenURLOptions(url: "https://example.com")
        open.postDom = .diffAfterQuiescence
        XCTAssertEqual(try CLIParser.parse(["open", "https://example.com", "--dom"]), .open(open))

        var handler = OpenURLOptions(url: "fixture://page", bundleID: "com.example.fixture")
        handler.postDom = .diffAfterQuiescence
        XCTAssertEqual(try CLIParser.parse(["open", "fixture://page", "--bundle-id=com.example.fixture", "--dom"]), .open(handler))
        XCTAssertThrowsError(try CLIParser.parse(["open", "fixture://page", "--bundle-id", ""]))
        XCTAssertThrowsError(try CLIParser.parse(["open", "fixture://page", "--bundle-id"]))
        XCTAssertThrowsError(try CLIParser.parse(["open", "fixture://page", "--bundle-id", "--json", "com.example.fixture"]))
        XCTAssertThrowsError(try CLIParser.parse(["open", "fixture://page", "--bundle-id", "-d", "phone", "com.example.fixture"]))

        XCTAssertEqual(
            try CLIParser.parse(["dismissAlert", "--index", "0"]),
            .driver(.dismissAlert(DismissAlertOptions(selection: .index(0))))
        )

        XCTAssertEqual(
            try CLIParser.parse([
                "dismissAlert", "--primary", "--scope", "springboard", "--wait", "3s",
            ]),
            .driver(.dismissAlert(DismissAlertOptions(
                selection: .visualPrimary,
                scope: .springboard,
                wait: 3
            )))
        )

        XCTAssertEqual(
            try CLIParser.parse(["dismissAlert", "--label", "Allow"]),
            .driver(.dismissAlert(DismissAlertOptions(selection: .label("Allow"))))
        )

        XCTAssertEqual(
            try CLIParser.parse(["dismissAlert"]),
            .driver(.dismissAlert(DismissAlertOptions()))
        )

        XCTAssertEqual(
            try CLIParser.parse(["oslog", "--pattern", "ready", "--flags", "i", "--timeout", "3", "--process", "Demo"]),
            .oslog(OSLogOptions(pattern: "ready", flags: "i", timeout: 3, source: .init(process: "Demo")))
        )

        XCTAssertEqual(
            try CLIParser.parse(["oslog", "--pid", "123"]),
            .oslog(OSLogOptions(source: .init(pid: 123)))
        )

        XCTAssertEqual(
            try CLIParser.parse(["oslog", "--timeout", "1", "--udid", "DEVICE-1"]),
            .oslog(OSLogOptions(timeout: 1, session: SessionOptions(udid: "DEVICE-1")))
        )

    }

    func testParsesProxyCommands() throws {
        XCTAssertEqual(
            try CLIParser.parse(["proxy", "start", "--interface=en0"]),
            .proxy(.start(interfaceName: "en0", serverOnly: false))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "start", "-i", "en1"]),
            .proxy(.start(interfaceName: "en1", serverOnly: false))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "start", "--server", "-i", "en1"]),
            .proxy(.start(interfaceName: "en1", serverOnly: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "configca"]),
            .proxy(.configca(markTrusted: false))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "configca", "--mark-trusted"]),
            .proxy(.configca(markTrusted: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "read", "--filter", "~m POST", "--raw", "--last", "5"]),
            .proxy(.read(filter: "~m POST", raw: true, last: 5))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "stop"]),
            .proxy(.stop(serverOnly: false))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "stop", "--server"]),
            .proxy(.stop(serverOnly: true))
        )

        XCTAssertEqual(
            try CLIParser.parse(["proxy", "doctor"]),
            .proxy(.doctor)
        )
    }

    func testParsesMediaImportAndGlobalJSON() throws {
        XCTAssertEqual(
            try CLIParser.parse(["media", "import", "/tmp/fixture.heic"]),
            .mediaImport(MediaImportOptions(path: "/tmp/fixture.heic"))
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation(["media", "import", "/tmp/fixture.mov", "--json"]),
            ParsedInvocation(
                command: .mediaImport(MediaImportOptions(path: "/tmp/fixture.mov")),
                json: true
            )
        )
        XCTAssertThrowsError(try CLIParser.parse(["media", "export", "/tmp/fixture.heic"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownCommand("media export"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["media", "import"])) { error in
            XCTAssertEqual(error as? CLIParseError, .missingRequiredArgument("photo-or-video"))
        }
    }

    func testSwipeAcceptsExplicitDirectionsAndRejectsEndpointConflicts() throws {
        for direction in ["forth", "back", "up", "down", "left", "right"] {
            XCTAssertEqual(try CLIParser.parse(["swipe", "--from", "List", "--find", "Target", "--dir", direction]),
                .driver(.swipe(to: nil, from: "List", find: "Target", dir: direction, distance: nil, traits: nil, cindex: nil, postDom: nil)))
            XCTAssertThrowsError(try CLIParser.parse(["swipe", "--from", "10,20", "--to", "50,60", "--dir", direction]))
        }
        for invalid in ["top", "bottom", "UP"] {
            XCTAssertThrowsError(try CLIParser.parse(["swipe", "--dir", invalid]))
        }
    }

    func testRejectsInvalidValuesAndUnknownOptions() {
        XCTAssertThrowsError(try CLIParser.parse(["devices"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownCommand("devices"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["swipe", "--dir", "forward"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("Invalid swipe dir: \"forward\", expected forth, back, up, down, left, or right"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "--label", "Ready", "--timeout", "abc"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("Invalid number: \"abc\""))
        }

        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "Ready", "--label", "Again"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("waitFor target can only be provided once"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "[", "--match", "regex"])) { error in
            XCTAssertTrue(String(describing: error).contains("invalid waitFor regular expression"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "Ready", "--timeout", "20000"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--timeout must be at most 300s; use an explicit ms or s suffix"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["config", "--ipa", "driver.ipa"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--ipa"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["start", "SIM-1", "SIM-2"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unexpectedArgument("SIM-2"))
        }

        let legacyOpenCommand = "open" + "URL"
        XCTAssertThrowsError(try CLIParser.parse([legacyOpenCommand, "--url", "https://example.com"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownCommand(legacyOpenCommand))
        }

        XCTAssertThrowsError(try CLIParser.parse(["dom", "--udid", "SIM-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--udid"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["tap", "General", "--udid", "SIM-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--udid"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["proxy", "start", "--udid", "SIM-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--udid"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["proxy", "configca", "--udid", "SIM-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--udid"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["proxy", "stop", "--udid", "SIM-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--udid"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["dom", "--raw", "--wait-quiescence"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("dom --raw cannot be combined with --wait-quiescence or --diff"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["dom", "--ocr"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--ocr"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["find", "General"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownCommand("find"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["oslog", "--process", "A", "--pid", "1"])) { error in
            XCTAssertTrue(String(describing: error).contains("--process and --pid are mutually exclusive"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["oslog", "--process", "A", "--process", "B"])) { error in
            XCTAssertTrue(String(describing: error).contains("--process can only be provided once"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["oslog", "--pid", "1", "--pid", "2"])) { error in
            XCTAssertTrue(String(describing: error).contains("--pid can only be provided once"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["oslog", "--bundle-id", "com.example"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--bundle-id"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["oslog", "--timeout", "0"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--timeout must be greater than 0"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["input", "--label", "Name", "--content", "Alpha"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("input --label was replaced by --tap <target>"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["input", "--content", "Alpha", "--traits", "Input"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--traits or --cindex require --tap with a label target"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["input", "--tap", "100,200", "--content", "Alpha", "--traits", "Input"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("point target does not support traits or cindex"))
        }
    }

    func testParsesDashPrefixedOptionValuesWhereSemanticallyValid() throws {
        XCTAssertEqual(
            try CLIParser.parse(["input", "--tap", "First name", "--content", "-Alpha"]),
            .driver(.input(tap: "First name", content: "-Alpha", delete: 0, enter: false, traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["tap", "General", "--offset", "-1,2", "--offset-ratio", "-.5,.25"]),
            .driver(.tap(target: "General", offset: "-1,2", offsetRatio: "-.5,.25", traits: nil, cindex: nil, postDom: nil))
        )

        XCTAssertEqual(
            try CLIParser.parse(["tap", "General", "--cindex", "-1"]),
            .driver(.tap(target: "General", offset: nil, offsetRatio: nil, traits: nil, cindex: -1, postDom: nil))
        )

    }

    func testRejectsNegativeNumericOptionsThatMeanDefaultsInDriver() {
        XCTAssertThrowsError(try CLIParser.parse(["longpress", "General", "--duration", "-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--duration must be non-negative"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "--label", "General", "--timeout", "-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--timeout must be greater than 0"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "General", "--timeout", "0"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--timeout must be greater than 0"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "--label", "General", "--cindex", "1.2"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("Invalid integer: \"1.2\""))
        }
        XCTAssertThrowsError(try CLIParser.parse(["waitFor", "--label", "General", "--cindex", "2147483648"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--cindex is out of Int32 range"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["dismissAlert", "--index", "-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--index must be non-negative"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["dismissAlert", "--primary", "--only-button"])) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--index, --label, --primary, and --only-button are mutually exclusive")
            )
        }
        XCTAssertThrowsError(try CLIParser.parse(["dismissAlert", "--scope", "other"])) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--scope must be one of: springboard, app, any")
            )
        }
        XCTAssertThrowsError(try CLIParser.parse(["dismissAlert", "--wait", "31s"])) { error in
            XCTAssertEqual(
                error as? CLIParseError,
                .invalidValue("--wait must be at most 30.0s")
            )
        }
        XCTAssertThrowsError(try CLIParser.parse(["tap", "General", "--dom", "-1"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--dom must be non-negative"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["tap", "General", "--dom", "0"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--dom must be at least 100ms"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["tap", "General", "--dom", "99"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--dom must be at least 100ms"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["tap", "General", "--dom", "1.5"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--dom must resolve to a whole number of milliseconds"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["proxy", "read", "--last", "0"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("--last must be greater than 0"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["activateApp", "com.example", "--log"])) { error in
            XCTAssertEqual(error as? CLIParseError, .invalidValue("activateApp --log requires --terminateExisting so the app starts with a fresh stdio pipe"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["terminateApp", "com.example", "--log"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--log"))
        }
        XCTAssertThrowsError(try CLIParser.parse(["terminateApp", "com.example", "--terminateExisting"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--terminateExisting"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["activateApp", "com.example", "--dom", "--no-wait"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unknownOption("--no-wait"))
        }

        XCTAssertThrowsError(try CLIParser.parse(["tap", "67", "269", "270"])) { error in
            XCTAssertEqual(error as? CLIParseError, .unexpectedArgument("270"))
        }
    }

    func testParsesGlobalJSONWithoutStealingOptionValues() throws {
        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "start",
                "--mac",
                "--log",
                "--json",
            ]),
            ParsedInvocation(
                command: .start(
                    StartOptions(
                        mac: true,
                        log: true
                    )
                ),
                json: true
            )
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation(["--json", "status"]),
            ParsedInvocation(command: .status(StatusOptions()), json: true)
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation(["status", "--json"]),
            ParsedInvocation(command: .status(StatusOptions()), json: true)
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation(["stop", "--json"]),
            ParsedInvocation(command: .stop, json: true)
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation(["tap", "General", "--json"]),
            ParsedInvocation(
                command: .driver(.tap(target: "General", offset: nil, offsetRatio: nil, traits: nil, cindex: nil, postDom: nil)),
                json: true
            )
        )
        XCTAssertEqual(
            try CLIParser.parseInvocation(["input", "--content", "--json"]),
            ParsedInvocation(
                command: .driver(.input(tap: nil, content: "--json", delete: 0, enter: false, traits: nil, cindex: nil, postDom: nil)),
                json: false
            )
        )
        XCTAssertFalse(CLIParser.requestsJSON(["proxy", "start", "-i", "--json"]))
        XCTAssertThrowsError(try CLIParser.parseInvocation(["proxy", "start", "-i", "--json"])) { error in
            XCTAssertEqual(error as? CLIParseError, .missingOptionValue("-i"))
        }
        XCTAssertEqual(
            try CLIParser.parseInvocation(["config", "--list", "--json"]),
            ParsedInvocation(command: .config(ConfigOptions(list: true)), json: true)
        )
    }

    func testParsesGlobalDeviceSelection() throws {
        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "--device",
                "real:DEVICE-1",
                "--json",
                "dom",
            ]),
            ParsedInvocation(
                command: .driver(
                    .dom(raw: false, waitQuiescence: false, diff: true)
                ),
                json: true,
                deviceID: "real:DEVICE-1"
            )
        )
        XCTAssertThrowsError(
            try CLIParser.parseInvocation([
                "dom",
                "--device",
                "real:DEVICE-1",
                "-d",
                "real:DEVICE-2",
            ])
        )

        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "dom",
                "-d",
                "mac",
                "--json",
            ]),
            ParsedInvocation(
                command: .driver(
                    .dom(raw: false, waitQuiescence: false, diff: true)
                ),
                json: true,
                deviceID: "mac"
            )
        )
    }

    func testParsesGestureSubcommandsAndGlobalFlags() throws {
        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "gesture", "pinch",
                "--center", "200,400",
                "--scale", "2.0",
                "--spread", "140",
                "--angle", "30",
                "--duration", "400ms",
                "--hold", "70ms",
                "--steps", "20",
                "-d", "dora",
                "-D",
                "--nodiff",
                "--json",
            ]),
            ParsedInvocation(
                command: .driver(.gesture(GestureOptions(
                    kind: .pinch,
                    center: "200,400",
                    scale: 2.0,
                    spread: 140,
                    angle: 30,
                    duration: 0.4,
                    hold: 0.07,
                    steps: 20,
                    postDom: .afterQuiescence
                ))),
                json: true,
                deviceID: "dora"
            )
        )

        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "gesture", "pan",
                "--from", "180,420",
                "--to", "270,330",
                "--spread", "100",
                "--duration", "350ms",
                "--hold", "0ms",
                "--json",
            ]),
            ParsedInvocation(
                command: .driver(.gesture(GestureOptions(
                    kind: .pan,
                    from: "180,420",
                    to: "270,330",
                    spread: 100,
                    duration: 0.35,
                    hold: 0.0
                ))),
                json: true
            )
        )

        // Negative rotation angles both as separate token and inline --angle=-45
        for angleArgs in [["--angle", "-45"], ["--angle=-45"]] {
            let invocation = try CLIParser.parseInvocation(
                ["gesture", "rotate"] + angleArgs + ["--radius", "110", "-d", "phone", "--json"]
            )
            XCTAssertEqual(
                invocation,
                ParsedInvocation(
                    command: .driver(.gesture(GestureOptions(
                        kind: .rotate,
                        angle: -45,
                        radius: 110
                    ))),
                    json: true,
                    deviceID: "phone"
                )
            )
        }

        XCTAssertEqual(
            try CLIParser.parseInvocation([
                "gesture", "drag",
                "--from", "100,200",
                "--to", "260,360",
                "--start-hold", "500ms",
                "--duration", "0.4s",
                "--hold", "100ms",
                "--steps", "24",
            ]),
            ParsedInvocation(
                command: .driver(.gesture(GestureOptions(
                    kind: .drag,
                    from: "100,200",
                    to: "260,360",
                    duration: 0.4,
                    startHold: 0.5,
                    hold: 0.1,
                    steps: 24
                ))),
                json: false
            )
        )

        // Device orientation `rotate` remains untouched
        XCTAssertEqual(
            try CLIParser.parse(["rotate", "--to", "landscape-right"]),
            .driver(.rotate(orientation: .landscapeRight, postDom: nil))
        )
    }

    func testRejectsInvalidGestureArguments() {
        let invalidInputs: [[String]] = [
            ["gesture"],
            ["gesture", "twist"],
            ["gesture", "pinch"],
            ["gesture", "pinch", "--scale", "1"],
            ["gesture", "pinch", "--scale", "0"],
            ["gesture", "pinch", "--scale", "-2"],
            ["gesture", "pinch", "--scale", "2", "--spread", "10"],
            ["gesture", "pinch", "--scale", "0.1", "--spread", "100"],
            ["gesture", "pinch", "--scale", "2", "--duration", "400"],
            ["gesture", "pinch", "--scale", "2", "--hold", "-10ms"],
            ["gesture", "pinch", "--scale", "2", "--traits", "Image"],
            ["gesture", "pinch", "--scale", "2", "--center", "100,200", "--traits", "Image"],
            ["gesture", "pinch", "--scale", "2", "--start-hold", "100ms"],
            ["gesture", "pan", "--from", "100,200"],
            ["gesture", "pan", "--from", "100,200", "--to", "100,200"],
            ["gesture", "pan", "--from", "100,200", "--to", "200,200", "--spread", "15"],
            ["gesture", "rotate"],
            ["gesture", "rotate", "--angle", "0"],
            ["gesture", "rotate", "--angle", "45", "--radius", "5"],
            ["gesture", "rotate", "--angle", "45", "--scale", "2"],
            ["gesture", "drag", "--from", "100,200", "--to", "100,200"],
            ["gesture", "drag", "--from", "100,200", "--to", "200,300", "--start-hold", "-5ms"],
            ["gesture", "drag", "--from", "100,200", "--to", "200,300", "--steps", "0"],
            ["gesture", "drag", "--from", "100,200", "--to", "200,300", "--steps", "601"],
        ]
        for args in invalidInputs {
            XCTAssertThrowsError(try CLIParser.parseInvocation(args), "Expected failure for: \(args)")
        }
    }
}
