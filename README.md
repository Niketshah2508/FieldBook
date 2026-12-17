# Fieldbook

A two-screen Flutter visit log for Android and iOS. Log a shop, choose an outcome, and optionally add a note and a photo. Today’s list shows the newest visit first and displays **Pending** or **Synced** beside each visit.


## Run

Use Flutter 3.44.4 (Dart 3.12) or a compatible newer stable SDK. Open a terminal in the folder containing pubspec.yaml. Connect an Android phone with USB debugging enabled or start an emulator. For iOS use macOS and Xcode. Use a physical device to check the camera.

```sh
flutter pub get
flutter run
```

## Two-minute interview demo

1. Open the top-right menu and select **Simulate sync failure**. This makes the local endpoint reject requests even on Wi-Fi.
2. Tap **Log visit**, enter a shop name, select **Follow up**, add a note and optionally take a photo. Tap **Save visit**. Check that the visit appears as **Pending**.
3. Enable airplane mode with Wi-Fi off, force-close the app, then reopen it. The row and its photo should still be on the phone. The simulated failure switch resets on restart.
4. Restore connectivity. Wait for automatic retry or tap the sync icon. Confirm that the same visit changes to **Synced**. If you skipped the restart, use **Restore sync** in the menu to clear the simulated outage.

## How it works

- SQLite commits the visit, compressed photo bytes and pending flag in one insert before the form closes. If the insert fails, the form stays open. The photo is independent of the camera's temporary file.
- Today's filter uses local midnight boundaries. Sync checks pending IDs across all days, including previous days.
- The worker runs on startup, resume, save and manual refresh. Failed sends retry after 5, 10, 20, 40 and then 60 seconds while the app is running. Concurrent requests schedule another pass. An individual failure does not block later visits.
- The fake endpoint copies a row into a local server table keyed by visit ID. If the app closes between copying and acknowledging, replaying the insert is safe. Only successful requests get marked synced.
- A TCP connection to example.com on port 443 checks reachability. Filtering that domain can delay sync. No visit data leaves the device. **Synced means accepted by the stub, not backed up remotely.** Clearing app data or uninstalling removes the database.
- The queue survives process termination. There is no background worker while the app is closed. Unsaved drafts are held in memory.

## Checks

```sh
flutter analyze
flutter test
```

Run `dart tool/check_sync.dart` for the standalone retry check. It forces the first request to fail and verifies that only that visit retries after five seconds. The widget test uses an in-memory store to exercise the screens. Use the airplane-mode walkthrough to check real SQLite persistence and camera behavior on a phone.
