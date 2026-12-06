# ios-use v2.2.0

- Add unified multitouch and precise drag gestures (`ios-use gesture pinch | pan | rotate | drag`) for iOS real devices (USB & remote `--connection`) and simulators, backed by synchronized multi-path `XCSynthesizedEventRecord` / `XCPointerEventPath` synthesis in the XCTest driver.
- Support configurable center/points, scale/span/dx/dy/angle, hold/duration/steps, and `--json` output with backward-compatible additive `DriverCommand.gesture` Fory framing.
- Harden XCTest event synthesis with dynamic completion timeouts (avoiding 5s truncation on longer gestures), full `BOOL` synthesis error reporting, and explicit `capabilityUnavailable` on the Mac PlayCover backend.

## Upgrade

Update the CLI, Driver and Mac Runtime together. Run
`ios-use config --udid <device-udid>` to update the real-device Driver.

For each running Mac App, stop it and run
`ios-use start --mac --app <source.app>` to prepare it with the updated Runtime.

```bash
curl -fsSL https://raw.githubusercontent.com/xhzq233/ios-use/v2.2.0/scripts/install.sh | bash -s -- --version v2.2.0
```
