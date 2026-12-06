---
name: "ios-use"
description: "Use ios-use to control apps on a real iOS device, Simulator, or Mac backend, including target setup and platform troubleshooting."
---

# ios-use

Use the App project's context for business entry points and expected results.
Keep an existing local or remote device session; device-host setup is separate
from using that session.

## Native CLI

When using the CLI, discover the target with `ios-use status`. With multiple
running Devices, pass `-d <id>` on UI commands; IDs are bare UDIDs, `mac`, or aliases chosen with remote start.
Use `ios-use --help` for the workflow and `ios-use help <command>` for command
options and examples.

### Observe, act and verify

```bash
ios-use dom
ios-use tap "Continue" -D
ios-use swipe --find "<target>" --from "<visible-anchor>" -D
ios-use input --tap "Search" --content "<query>" -D
ios-use waitFor "Loading" --match contains --gone --timeout 20s
```

- On Mac, a visible button or label inside a table/collection cell can be
  targeted directly; a containing cell does not by itself make the target ambiguous.
  Hit testing still rejects covered controls and competing descendants.
- Target the label or value shown in DOM, not a whole row: for `Result=idle`,
  use `"Result"` or `"idle"`. Narrow repeated matches with `--traits`, or name
  a parent and use `--cindex` to select its child. To reach an offscreen item,
  use its label with a visible anchor in the same list.
- Use `gesture pinch|pan|rotate|drag` for canvas multi-touch or precise timed drags
  (e.g. `gesture pinch --scale 2.0`, `gesture pan --from x1,y1 --to x2,y2`,
  `gesture rotate --angle 45`, `gesture drag --from x1,y1 --to x2,y2 --start-hold 500ms`).
  Keep `ios-use rotate` for device orientation and `ios-use gesture rotate` for on-screen
  two-finger rotation. On animated canvases (bounce-back, fit animations), wait 300–500ms
  after a gesture before capturing a verification screenshot.
- Use `swipe --from <label|x,y> --to <label|x,y>` for a direct drag between
  visible endpoints. Use `--find <label>` instead of `--to` to scroll until an
  item is visible in the anchor's list. Finding an item does not tap it.
- Use `--dir up|down|left|right` with `--find` or `--distance` when the scroll
  direction is known. These directions navigate through content (`down` means
  toward lower content, with the finger moving up); they never switch axes or reverse, and
  do not mean scrolling all the way to an edge. If a virtualized target is exposed
  only after it has been passed, observe again and search in the opposite direction. `forth/back` retain automatic
  axis selection. Update CLI, Driver and Mac Runtime together for the new values.
- If automatic search cannot infer an axis safely inside a nested container,
  specify one of those four directions, or use explicit `--from x,y --to x,y`
  endpoints inside the intended container, then observe again. Automatic search only
  tries the other axis for uncertain standalone containers before any progress;
  it does not probe nested containers or add probes to distance/endpoint drags.
- Append `-D` (alias `--dom`) to actions to see the result. `dom` and `-D`
  return a full tree initially, then changes when useful: `+` adds, `-` removes,
  and `~` updates an item. Read changes together with the preceding tree.
- Use `dom --nodiff` when you need the complete current page or no longer have
  the earlier observations. Use `dom --nodiff --json` for element coordinates,
  or `screenshot` to inspect appearance.
- Verify the requested result in the returned output. For loading, use
  `waitFor` with an observed label or loading indicator. `-D 300ms` adds a fixed
  delay; it does not wait for loading to finish.
- If a connected iPhone is asleep and has no passcode, `ios-use home` can wake
  its screen. The command presses Home, so it can also leave the current App when
  the phone is already unlocked. It cannot unlock a passcode-protected iPhone.
- If an action fails, read its error and suggested matches before retrying.
  Use `dom` to inspect the current page. On a real device or Simulator,
  `dom` also rechecks which App is in the foreground.
- When an iOS system permission dialog (`Allow`, `允许`, `要求 App 不跟踪`,
  etc.) blocks interaction, use `ios-use dismissAlert` (`--label "<button>"` or
  `--only-button`) rather than `tap` against the foreground App tree.
- When a crash, hang, incorrect result or broken documented workflow suggests
  an ios-use defect, proactively [report it upstream](references/report.md):
  search for an existing issue, then submit a redacted report or add new evidence
  to the matching issue. Do not wait for the user to request an issue or require
  them to reproduce the environment. Report available evidence and mark unknowns;
  respect a user's instruction not to report. Routine target misses or expected
  setup errors alone do not need issues.
- Keep page-dependent actions sequential. Run a known route in one tool call,
  using `&&` or a script with `set -euo pipefail` so failures stop later steps.
  Observe at entry, unknown branches and the final result; omit intermediate
  `-D`, `dom` and screenshots when the next action is already known. Use
  `waitFor` at actual loading boundaries, not a fixed sleep after every action.
  If a step fails, inspect that step and continue from the current page rather
  than repeating the successful route. Parallelize only independent Devices
  or independent read-only observations.
- Save successful reusable routes as small `.sh` scripts in the App project with
  `set -euo pipefail`, stable labels and waits, rather than rediscovering them or
  retaining stale coordinates. A one-off action does not require a saved script.

### Fast text entry

- Send the entire string in one `input --content` call, and combine focus with
  entry using `--tap`. When the intended field is already focused, omit `--tap`;
  Mac input then edits the live responder without a full page traversal.
- On Mac native text fields, replace existing content with
  `input --tap "<field>" --replace --content "<text>"`. Empty content clears
  the field. Selection and insertion happen in one native operation; do not
  read the old value just to issue repeated deletes. `--replace` cannot be
  combined with `--delete` and does not support XCTest, Web, secure or custom
  inputs. Keep verification-code/PIN controls on the App's verified workflow.
- Fill known fields sequentially in one script/tool call and inspect the final
  values once. Mac native input checks the exact edited value before returning
  success; this does not prove that the form was saved.
- Prefer a verified App deep link with `open` for a known destination, then
  wait for its destination condition; dispatch alone does not prove arrival.

## Target setup and other workflows

Read only the reference needed for the task:

- No running target, upgrade, signing, DDI or Mac setup: [setup and recovery](references/setup.md).
- Simulator: [Simulator](references/simulator.md).
- App lifecycle, rotation, screenshots or animation evidence: [App actions and evidence](references/apps-and-evidence.md).
- HTTP/HTTPS capture: [Proxy](references/proxy.md).
- Frida or native dylib patches: [Frida debug](references/frida-debug.md).
- Suspected ios-use defect or explicit feedback request: [Report](references/report.md).

## Install or update

On the device's Mac host, install the CLI and Skill:

```bash
curl -fsSL https://raw.githubusercontent.com/xhzq233/ios-use/main/scripts/install.sh | bash -s --
```

The Skill is installed at `~/.ios-use/skill`. To expose it in another existing
skills directory, create a link:

```bash
ln -s "$HOME/.ios-use/skill" /path/to/skills/ios-use
```

The installer accepts `--version <tag>` and `--no-skill` to skip the default
`~/.agents/skills/ios-use` link. Skill files still update with the CLI; existing
discovery paths are preserved.

Keep credentials and signing material out of commands and reports.
Redact device identifiers and signed URLs before sharing artifacts.

## Linux hosts

Linux x86_64 supports remote devices through a provider connection. Use
ios-use 2.1.0 or newer with a matching Driver.
The provider signs/installs the Driver and keeps the device connection alive:

```bash
ios-use start -d phone --connection device-connection.json
ios-use apps -d phone
ios-use activateApp com.example.app --terminateExisting --log -d phone --json
ios-use dom -d phone
ios-use screenshot -d phone
ios-use oslog -d phone --timeout 5s
ios-use media import photo.png -d phone
ios-use file ls com.example.app -d phone
ios-use stop -d phone
```

ios-use owns XCTest, App management, URL opening, `oslog`, `media import`, and
App stdout/stderr, and automatically relaunches XCTest once on transient runner
disconnects while the provider transport stays up. `stop` stops XCTest and log
capture; release the provider lease separately. Linux screenshots omit OCR. See
[setup](references/setup.md) for connection details.
