# Mac Permission Fixer

[![Build and test](https://github.com/yusuffft/mac-permission-fixer/actions/workflows/ci.yml/badge.svg)](https://github.com/yusuffft/mac-permission-fixer/actions/workflows/ci.yml)

A native macOS app that finds app permissions that look on but no longer work, explains why in plain English, and helps you repair them.

![Demo: a permission looks on but does not work. The app finds it, explains why and resets it](docs/demo.gif)

[Watch it with sound](https://github.com/yusuffft/mac-permission-fixer/releases/download/v1.1/demo.mp4). The apps in the demo are made up.

## The problem

macOS stores a signature rule, a kind of ID card, with each permission you approve. If an app's signature later changes, for example after some updates, the old approval no longer matches. The switch in System Settings still looks on, but the app is refused. Mac Permission Fixer finds these entries and resets them so you can approve the app again.

This affects Screen Recording, Accessibility, Input Monitoring, Full Disk Access, Camera and Microphone permissions. A changed signature is one cause of this problem, not the only one.

## Install

**Download:** get the zip from the [latest release](https://github.com/yusuffft/mac-permission-fixer/releases/latest). It is for Apple silicon Macs.

1. Unzip it and move Mac Permission Fixer to Applications.
2. Open it. macOS blocks it the first time, because the app is not notarized by Apple. That needs a paid developer account.
3. If you trust it, go to System Settings → Privacy & Security, scroll down and click **Open Anyway**.
4. Turn on Full Disk Access for the app when it asks. It needs this to read the permission list.

**Updating from an older version?** Replace the app, then remove Mac Permission Fixer from the Full Disk Access list with − and add it again with +. Its signature changed, so the old approval no longer matches. Yes, that is the same problem this app fixes.

An app with Full Disk Access can read a lot, so you should not have to take my word for it. The code is short, and you can [build it yourself](#build-from-source) instead.

## How it works

1. Reads the macOS TCC (Transparency, Consent, Control) permission databases.
2. For each entry that is "allowed", checks whether every installed copy of the app still matches the signature macOS recorded. If copies disagree, it says **Not Sure** instead of guessing.
3. Shows a plain-English status for each app: **Broken**, **Not Sure**, **App Missing**, **Off**, or **Working**.
4. Click any row, or use the arrow keys and Return, to see a full explanation and what to do next. For a broken permission, two dot patterns show the signature macOS saved next to the one the app has now. Red dots are different.
5. For broken permissions, one click resets the permission using `tccutil` — Apple's own tool — then opens System Settings so you can approve the app again. When you come back, the app checks again and tells you if it works. System Settings calls the Screen Recording page "Screen & System Audio Recording", and macOS 27 calls the Accessibility page "Device Control and Data Access".

## Screenshots

| Results | Welcome | Fix sheet |
|---|---|---|
| ![Results screen: 1 broken](docs/screenshot-results.png) | ![Welcome screen that shows which switch to turn on](docs/screenshot-welcome.png) | ![Fix sheet comparing the saved signature with the app today](docs/screenshot-fix.png) |

## Motion and sound

The app animates and makes small sounds. You can turn both off in the **View** menu, and sounds also with the speaker button. If Reduce Motion is on in System Settings, the animations are off until you turn them on in the View menu.

## Permissions covered

- Screen Recording
- Accessibility
- Input Monitoring
- Full Disk Access
- Camera (macOS 26 and earlier)
- Microphone (macOS 26 and earlier)

## Requirements

- macOS 14 (Sonoma) or later
- Full Disk Access granted to the app (required to read the TCC database)

## Privacy

- Reads TCC databases read-only. Never modifies them directly.
- Runs repairs only via `/usr/bin/tccutil`, Apple's own command-line tool.
- No network access. No telemetry. No analytics.
- Open source under the MIT license.

## Build from source

```bash
./build.sh
open MacPermissionFixer.app --args --demo
```

Demo mode shows five made-up apps (all five statuses) and never changes anything on your Mac. You can go through the whole repair, including the switch at the end.

Requires macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`).

If your compiler needs a different path, create a `local.env` file (ignored by Git) with `SWIFTC=...` and `SDK=...`.

The app is ad-hoc signed, not with an Apple Developer account. Rebuilding changes its signature, so macOS may ask you to re-grant Full Disk Access after each build.

## Run tests

```bash
./test.sh
```

Exit code 0 means every test passed. The tests use made-up databases and small test programs. They never read your real permissions or run `tccutil`.

## Try a real repair safely

`make_test_app.sh` builds a small app called Permission Test, so you can break and repair a permission without touching an app you use:

1. Run `./make_test_app.sh 1`, open Permission Test and allow Accessibility in System Settings.
2. Run `./make_test_app.sh 2`. This swaps in a version with a different signature.
3. Scan with Mac Permission Fixer. Permission Test shows as **Broken**. Fix it.
4. Scan again. The old approval is gone and the app can ask again.

## What has been tested

On one Apple silicon Mac with macOS 27.0.1, December 2026. Real scans and a full real repair were done with versions 1.0 and 1.1. Version 1.1.1 only corrects the names of two System Settings pages.

- A real scan of 153 permissions.
- A full real repair of Accessibility on the test app: Working, then Broken after its signature changed, then reset, approved again and Working.
- `tccutil` also reset Full Disk Access for this app. One-click repair of Screen Recording, Input Monitoring, Camera and Microphone has not been tried on a real app.

## Limits

- **macOS 27 and later:** Camera and Microphone cannot be checked, because macOS no longer lets apps read them. The other four can be checked.
- Finds changed signatures only. It cannot detect other causes, such as a bug in the app or in macOS.
- The app targets macOS 14 and later, but it has only been used on macOS 27.0.1. Older versions and Intel Macs are untested.
- Macs managed by a company or school may have rules this app cannot see.
- It cannot approve a permission for you. Only you can, in System Settings.
- Programs that macOS recorded by file location are checked, but you repair them by hand. `tccutil` cannot reset them one at a time.
- Approvals left behind by deleted apps are listed but not reset.

## Report a problem

Open an [issue](https://github.com/yusuffft/mac-permission-fixer/issues/new/choose) with your macOS version and what happened. For security problems, see [SECURITY.md](SECURITY.md).

## License

MIT. See the [LICENSE](LICENSE) file. To understand the code, start with [HOW_IT_WORKS.md](HOW_IT_WORKS.md).
