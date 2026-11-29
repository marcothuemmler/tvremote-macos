<p align="center">
  <img src="TVRemoteApp/Assets.xcassets/AppIcon.appiconset/AppIcon-256.png" width="120" alt="TV Remote app icon">
</p>

<h1 align="center">TV Remote for macOS</h1>

<p align="center"><strong>Your Apple TV, right from your Mac.</strong></p>
<p align="center">A native menu bar remote with intuitive trackpad navigation, instant access to favorite apps, Now Playing controls, and a keyboard that is ready when you need it.</p>

<p align="center">
  <img alt="macOS 14.6+" src="https://img.shields.io/badge/macOS-14.6%2B-000000?logo=apple&logoColor=white">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI and AppKit" src="https://img.shields.io/badge/SwiftUI%20%2B%20AppKit-native-blue">
</p>

<!-- Add real screenshots here when available. Suggested: remote panel, app favorites, and keyboard notification. -->

## Overview

TV Remote brings the familiar Apple TV remote experience to macOS. Swipe across the touch surface to navigate, click to select, jump straight into your favorite apps, or type with your Mac keyboard instead of navigating an on-screen keyboard.

The app lives in the menu bar, stays out of the Dock, and remembers your preferred Apple TV. It is built with SwiftUI and AppKit and powered by [ItsytvCore](https://github.com/nickustinov/itsytv-core).

## Features

### A remote designed for your trackpad

- Swipe in any direction using a trackpad or compatible precision-scrolling input device.
- Click the touch surface to select an item.
- Adjust swipe sensitivity, touch area height, click feedback, and gesture hints.
- Reverse horizontal and vertical swipe directions independently.
- Access Back, TV/Home, Play/Pause, power, and mute controls.
- Hold Back to return to the Home Screen, or hold Power to put a connected Apple TV to sleep.

### Your favorite apps, one click away

- Browse and search installed Apple TV apps.
- Launch apps directly from the menu bar.
- Pin favorites to a dedicated shelf and drag to rearrange them.
- Keep separate favorites for each Apple TV.

### Stay in control of playback

- View available Now Playing information and artwork.
- Follow playback progress and seek directly within supported media.
- Jump backward or forward by ten seconds when supported.
- Hide the Now Playing section for a more compact remote.

### Type naturally with your Mac keyboard

- Enter text into active Apple TV text fields using a dedicated native keyboard panel.
- Show the keyboard automatically when appropriate while using the remote.
- Enable optional macOS notifications when Apple TV requests text input, even while the remote is not in the foreground.
- Open the keyboard directly from a notification.

### Made for macOS

- Native SwiftUI menu bar interface with AppKit-powered input and auxiliary windows.
- Local device discovery, four-digit PIN pairing, and preferred-device restoration on launch.
- Switch between discovered Apple TVs, disconnect, or forget a paired device.
- Optional launch at login and persistent interface preferences.
- Sandboxed application with local network access.

## Requirements

- macOS 14.6 or later.
- An Apple TV reachable from your Mac on the local network.
- A trackpad or compatible precision-scrolling device for swipe navigation.
- Xcode for building from source (the supplied project was created with Xcode 26.5).

Media controls, artwork, app discovery, and power functions depend on the connected Apple TV, its software, and the active media application. Not every player exposes all commands.

## Getting started

### Build from source

1. Download or clone this project's source code.
2. Open `TVRemoteApp.xcodeproj` in Xcode:

   ```sh
   open TVRemoteApp.xcodeproj
   ```

3. Allow Xcode to resolve the Swift Package Manager dependencies.
4. If signing requires attention, select your own development team under **Signing & Capabilities** for the relevant targets.
5. Select the `TVRemoteApp` scheme and **My Mac** as the destination, then press **⌘R** to build and run.

### Connect your Apple TV

1. Click the TV Remote icon in the macOS menu bar.
2. Allow local network access if macOS asks for permission.
3. Choose your Apple TV from the device menu.
4. If prompted, enter the four-digit pairing code displayed on your television.
5. Once connected, swipe on the remote surface to navigate and click to select.

The app remembers your preferred device and attempts to reconnect when it launches.

## Remote controls

| Control | Action |
| --- | --- |
| Swipe surface | Navigate the Apple TV interface |
| Click surface | Select the focused item |
| Back | Go back |
| Hold Back | Return to the Home Screen |
| TV / Home | Send the TV/Home button command |
| Play / Pause | Toggle playback |
| Power (connected) | Open Control Center |
| Hold Power (connected) | Put Apple TV to sleep |
| Power (disconnected, remembered device) | Attempt to wake Apple TV |
| Mute | Toggle mute when the media connection is available |
| −10 / +10 seconds | Jump backward or forward when supported |
| Playback progress | Seek to a position when supported |

## Make it yours

The remote's settings let you tailor its appearance and behavior without leaving the menu bar.

| Setting | Options |
| --- | --- |
| Touch Area Height | Compact, Standard, Tall |
| Swipe Sensitivity | Slow, Standard, Fast |
| Swipe Pad Hint | First Use, Always Visible, Never on Pad |
| Touchpad Click Highlight | On / Off |
| Invert Horizontal Swipes | On / Off |
| Invert Vertical Swipes | On / Off |
| Show Apps & Favorites | On / Off |
| Show Now Playing | On / Off |
| Keyboard Notifications | On / Off |
| Launch at Login | On / Off |

## Troubleshooting

| Issue | What to try |
| --- | --- |
| Apple TV does not appear | Check that both devices are on the same local network and choose **Refresh Devices**. |
| Local network access is denied | Enable TVRemoteApp in **System Settings → Privacy & Security → Local Network**. |
| Pairing or connection fails | Check that Apple TV is reachable, refresh devices, and retry pairing. If necessary, forget the device and pair again. |
| Swiping does not work | Use a trackpad or precision-scrolling input device; ordinary mouse-wheel events may not provide the required gesture data. |
| Seeking or skipping is unavailable | The current media app may not advertise the required playback commands. |
| Keyboard notifications do not appear | Enable Keyboard Notifications in the remote and allow notifications in macOS System Settings. |
| Launch at Login needs approval | Open **System Settings → General → Login Items & Extensions** and review the app's permissions. |

Debug builds also expose playback diagnostics for investigating player capabilities and timing information.

## Development

The application uses SwiftUI for presentation, AppKit for precise gesture handling and native windows, and ItsytvCore for Apple TV communication. The core dependency is pinned to a specific revision of the [marcothuemmler/itsytv-core](https://github.com/marcothuemmler/itsytv-core) fork through Swift Package Manager.

```text
TVRemoteApp/
├── TVRemoteApp.xcodeproj/
├── TVRemoteApp/
│   ├── Assets.xcassets/
│   ├── Remote/                  # Remote panel, gestures, controls and discovery probe
│   ├── Playback/                # Now Playing, commands and playback timeline
│   ├── Keyboard/                # Text input panel and keyboard notifications
│   ├── TVRemoteAppApp.swift     # Menu bar scene
│   ├── TVRemoteAppDelegate.swift # Lifecycle and preferred-device restoration
│   ├── TVAppLauncher.swift      # App browser and favorites shelf
│   ├── TVFavoriteApps.swift    # Favorites persistence logic
│   ├── TVPairingWindow.swift    # PIN pairing interface
│   ├── TVPairingCode.swift      # PIN normalization
│   └── LoginItemSettings.swift  # Launch at login
└── TVRemoteAppTests/            # Swift Testing unit tests
```

### Run the tests

In Xcode, select the `TVRemoteApp` scheme and press **⌘U**. Alternatively, from the project root:

```sh
xcodebuild test \
  -project TVRemoteApp.xcodeproj \
  -scheme TVRemoteApp \
  -destination 'platform=macOS'
```

The test suite covers playback timeline calculations, favorites persistence and migration, and pairing-code normalization. The shared test scheme disables normal device scanning and keyboard notification startup during debug unit tests and enables code coverage.

## Acknowledgments

TV Remote builds on the work of [Nick Ustinov](https://github.com/nickustinov) and the [ItsytvCore](https://github.com/nickustinov/itsytv-core) project, which provides the underlying Apple TV communication layer. This application uses a [fork of ItsytvCore](https://github.com/marcothuemmler/itsytv-core) and provides its own macOS remote interface and interaction features.

See also [Itsytv for macOS](https://github.com/nickustinov/itsytv-macos), the original macOS application in the Itsytv ecosystem.

## License

The application source does not currently include a license file. See the upstream dependencies for their respective licenses. No license for this application's own source code is granted by this README.

---

<p align="center">An independent project, not affiliated with or endorsed by Apple Inc.</p>
