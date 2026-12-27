# How Mac Permission Fixer works

## The short version

macOS keeps a database of which apps are allowed to access sensitive features (camera, microphone, screen recording, etc.). With each approval it stores a rule describing the app's signature. Most updates still match that rule. Some do not, for example when the developer signs the app differently. Then the permission looks on, but macOS refuses the app.

Mac Permission Fixer reads that database, checks each allowed entry against the app's current signature, and tells you which ones have drifted.

## The database

macOS stores permission records in SQLite databases called `TCC.db` (Transparency, Consent, Control):

- **User database:** `~/Library/Application Support/com.apple.TCC/TCC.db`
- **System database:** `/Library/Application Support/com.apple.TCC/TCC.db`

The system database holds Screen Recording, Accessibility, Input Monitoring and Full Disk Access. The user database holds Camera and Microphone.

Reading them needs Full Disk Access. From macOS 27, Apple keeps the user database where no app can read it, so Camera and Microphone are not checked there. The app says so instead of guessing.

## What each status means

| Status | What it means |
|---|---|
| **Working** | The app has the permission and its code signature still matches. Should work. |
| **Broken** | The app has the permission, but its code signature no longer matches. The permission may silently fail. |
| **Off** | The permission was denied or never approved. Nothing is wrong; the app just doesn't have it. |
| **App Missing** | macOS has a permission record for an app that could not be found on this Mac. |
| **Not Sure** | It could not be checked safely: no stored rule, copies of the app that disagree, or an unexpected error. The app never guesses. |

## What "Fix" does

Clicking Fix runs:

```
/usr/bin/tccutil reset <service> <bundleID>
```

This removes the stale permission record. The next time the app needs that permission, macOS will prompt you to allow or deny it — and this time, it will record the current signature correctly.

## Where each part lives

| File | Job |
|---|---|
| `TCCReader.swift` | Reads the two permission databases, read-only |
| `DataProvider.swift` | Finds the installed copies of each app and runs the scan |
| `SignatureChecker.swift` | Asks macOS whether an app still matches the stored rule |
| `DecisionEngine.swift` | Turns those facts into one of the five results |
| `RepairRunner.swift` | Checks the app ID, then runs `tccutil` for one app and one permission |
| `Fingerprint.swift` | Turns a signature rule into a picture of 64 dots |
| `AppState.swift` | Connects the logic to the screens |
| `RootView.swift` | Decides which screen shows, and moves between them |
| `WelcomeView.swift`, `ResultsView.swift`, `FixView.swift` | The three screens |
| `Theme.swift` | Colours, buttons, the switch and the shared animations |
| `Sounds.swift` | Plays the short sounds. `Resources/make_sounds.py` makes them |

## Three small changes to try alone

After each one, run `./test.sh`, then `./build.sh`, and look at the app in demo mode.

1. **Change some wording.** In `WelcomeView.swift`, edit "One switch first." Only the headline on the first screen changes.
2. **Add a sixth demo app.** In `DataProvider.swift`, copy one record inside `loadRecords()` and give it a new name. Test T14a will fail because it expects five. Update that number and explain why the test caught it.
3. **Change the order.** In `Models.swift`, swap the `sortOrder` numbers of Not Sure and App Missing. App Missing now comes first in the list.

## The dot patterns

A signature rule is not readable, so the app turns it into a picture. It runs the rule through SHA-256 and uses the first 64 bits: 1 is a dark dot, 0 is a light one. The same rule always gives the same picture, and a different rule gives a different one. The dots only show *that* something changed. The app never uses them to decide if a permission is broken; macOS does that check.

## Safety

- The app never modifies your TCC database. It reads the database to show you what permissions are recorded, but it never writes to it.
- It only calls `/usr/bin/tccutil`, which is Apple's own tool for managing permissions.
- A reset removes one approval for one app. Until you approve it again, the app cannot use that permission.
- There is no undo button, but you can approve the app again in System Settings.
