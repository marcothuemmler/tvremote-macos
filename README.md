<p align="center">
  <img src="AppIcon.icon/Assets/AppIcon-1024.png" width="120" alt="TV Remote app icon">
</p>

<h1 align="center">TV Remote for macOS</h1>

<p align="center"><strong>Your Apple TV, right from your Mac.</strong></p>
<p align="center">A native menu bar remote with intuitive trackpad, directional pad, and keyboard navigation, instant access to favorite apps, Now Playing controls, and a keyboard that is ready when you need it.</p>

<p align="center">
  <img alt="macOS 14.6+" src="https://img.shields.io/badge/macOS-14.6%2B-000000?logo=apple&logoColor=white">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI and AppKit" src="https://img.shields.io/badge/SwiftUI%20%2B%20AppKit-native-blue">
  <a href="https://github.com/marcothuemmler/tvremote-macos/releases"><img alt="GitHub release" src="https://img.shields.io/github/v/release/marcothuemmler/tvremote-macos?include_prereleases"></a>
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-blue.svg"></a>
</p>

<p align="center">
  <a href="https://github.com/marcothuemmler/tvremote-macos/releases"><strong>Download TV Remote</strong></a>
</p>

## Screenshots

The remote in touchpad mode (left) and directional pad mode (right), with favorites, Now Playing, and volume controls at the bottom.

<p align="center">
  <img src="docs/screenshots/remote-light.png" width="300" alt="Light-mode remote with a touchpad, favorites, playback progress, and volume controls">
  <img src="docs/screenshots/remote-dark.png" width="300" alt="Dark-mode remote with a directional pad, favorites, playback progress, and volume controls">
</p>

### Native keyboard integration

Press **⌘K** in the connected remote to open the floating keyboard panel and type directly into an Apple TV text field.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/keyboard-dark.png">
    <img src="docs/screenshots/keyboard-light.png" width="800" alt="Floating Apple TV keyboard showing spring blender beside the remote, with Spring paused and volume controls at the bottom">
  </picture>
</p>

Enable **Settings → Keyboard Notifications** to get a **Type on Apple TV** notification when a text field opens while the remote is out of focus. Click the notification or choose **Open Keyboard** to open the floating text field.

The Now Playing thumbnail uses a cropped frame from *Spring* © Blender Foundation. [Film and credits](https://studio.blender.org/projects/spring/pages/about/) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Overview

TV Remote brings the familiar Apple TV Remote experience from iOS to macOS. Navigate using your trackpad, a Siri Remote-inspired directional pad, or your Mac keyboard. Jump straight into your favorite apps, control media playback, or type with your Mac keyboard instead of navigating an on-screen keyboard.

The app lives in the menu bar, stays out of the Dock, and remembers your preferred Apple TV. It is built with SwiftUI and AppKit and powered by [ItsytvCore](https://github.com/nickustinov/itsytv-core).

## Features

### A remote designed for your Mac

- Swipe in any direction using a trackpad or compatible precision-scrolling input device.
- Click the touch surface to select an item.
- Switch to a Siri Remote-inspired directional pad for conventional mouse navigation.
- Navigate with your Mac keyboard, including held directional keys.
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
- A trackpad or compatible precision-scrolling device for optional swipe navigation. Directional pad and keyboard navigation are available as alternatives.
- Apple Silicon or Intel Mac.
- Xcode with Swift 6.2 or later for building from source (CI uses Xcode 26.3).

Media controls, artwork, app discovery, and power functions depend on the connected Apple TV, its software, and the active media application. Not every player exposes all commands.

## Getting started

### Install from GitHub Releases

1. Download the universal DMG from the [Releases page](https://github.com/marcothuemmler/tvremote-macos/releases). Choose the desired preview release if no stable release is available.
2. Open the disk image and drag **TV Remote** into Applications.
3. Launch TV Remote from Applications and look for its icon in the macOS menu bar.
4. Follow the connection instructions below.

#### macOS security notice

Preview builds are ad-hoc signed and are not notarized by Apple. macOS may initially block the application from opening. If you have verified the download and trust it, open **System Settings → Privacy & Security** and select **Open Anyway** when available.

When switching between locally built and downloaded versions, or updating an ad-hoc signed build, macOS may ask for permission to access existing Apple TV pairing credentials in the Keychain.

To check the downloaded DMG against its accompanying `.sha256` file, place both files in the same directory and run `shasum -a 256 -c` followed by the checksum filename in Terminal. A matching checksum verifies integrity, not publisher identity.

### Build from source

1. Clone the repository:

   ```sh
   git clone https://github.com/marcothuemmler/tvremote-macos.git
   cd tvremote-macos
   ```
2. Open `TVRemoteApp.xcodeproj` in Xcode:

   ```sh
   open TVRemoteApp.xcodeproj
   ```

3. Allow Xcode to resolve the Swift Package Manager dependencies.
4. Configure code signing if needed. The project uses the shared `Signing.xcconfig` configuration, which optionally includes a local `Signing.local.xcconfig` file. To use your own Apple Developer team, create `Signing.local.xcconfig` in the repository root with the following content:

   ```xcconfig
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   ```

   Replace `YOUR_TEAM_ID` with your Apple Developer Team ID. The local file is excluded from Git and should not be committed. If you prefer, you can configure signing for your own environment directly in Xcode instead.

5. Select the `TVRemoteApp` scheme and **My Mac** as the destination, then press **⌘R** to build and run.

### Connect your Apple TV

1. Click the TV Remote icon in the macOS menu bar.
2. Allow local network access if macOS asks for permission.
3. Choose your Apple TV from the device menu.
4. If prompted, enter the four-digit pairing code displayed on your television.
5. Once connected, swipe on the remote surface to navigate and click to select, or choose **Settings → Navigation Mode → Directional Pad** to use clickable directions.

The app remembers your preferred device and attempts to reconnect when it launches.

## Remote controls

| Control | Action |
| --- | --- |
| Swipe surface | Navigate the Apple TV interface |
| Click surface | Select the focused item |
| Directional Pad | Click a direction on the outer ring to navigate or the center to select |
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

### Keyboard navigation

When the connected remote opens, its navigation area receives keyboard focus. Use Tab to move focus to other controls; text fields and the separate Apple TV keyboard panel retain their normal keyboard behavior. Click the touch surface or directional pad to return focus to remote navigation, or Tab back to it.

| Key | Action |
| --- | --- |
| Arrow keys | Navigate (hold for continuous navigation) |
| Return | Select |
| Escape | Back |
| Space | Play / Pause |
| Home | TV / Home |


## Make it yours

The remote's settings let you tailor its appearance and behavior without leaving the menu bar.

| Setting | Options |
| --- | --- |
| Navigation Mode | Touchpad, Directional Pad |
| Touch Area Height | Compact, Standard, Tall |
| Swipe Sensitivity | Slow, Standard, Fast |
| Swipe Pad Hint | First Use, Always Visible, Never on Pad |
| Touchpad Click Highlight | On / Off |
| Invert Horizontal Swipes | On / Off |
| Invert Vertical Swipes | On / Off |
| Show Apps & Favorites | On / Off |
| Show Now Playing | On / Off |
| Global Keyboard Shortcut | **⌃⇧⌘R** shows or hides the remote while TV Remote is running. Change, clear, or restore the default shortcut in Settings. |
| Keyboard Notifications | On / Off |
| Launch at Login | On / Off |

## Troubleshooting

| Issue | What to try |
| --- | --- |
| Apple TV does not appear | Check that both devices are on the same local network and choose **Refresh Devices**. |
| Local network access is denied | Enable TVRemoteApp in **System Settings → Privacy & Security → Local Network**. |
| Pairing or connection fails | Check that Apple TV is reachable, refresh devices, and retry pairing. If necessary, forget the device and pair again. |
| Swiping does not work | Use a trackpad or precision-scrolling input device, or switch to **Directional Pad** in Settings. Ordinary mouse-wheel events may not provide the required gesture data. |
| Keyboard navigation does not work | Make sure the remote is connected and click the touch surface or directional pad to restore navigation focus. |
| Seeking or skipping is unavailable | The current media app may not advertise the required playback commands. |
| Keyboard notifications do not appear | Enable Keyboard Notifications in the remote and allow notifications for TV Remote in **System Settings → Notifications**. If notifications were previously denied, enable them manually in System Settings. |
| Launch at Login needs approval | Open **System Settings → General → Login Items & Extensions** and review the app's permissions. |

Debug builds also expose playback diagnostics for investigating player capabilities and timing information.

## Known issues

- Preview builds are not notarized, and Keychain authorization may be requested again after an update.

TV Remote is an early development preview. Feedback and bug reports are welcome through [GitHub Issues](https://github.com/marcothuemmler/tvremote-macos/issues).

## Development

The application uses SwiftUI for presentation, AppKit for precise gesture handling and native windows, and ItsytvCore for Apple TV communication. The core dependency is pinned to a specific revision of the [marcothuemmler/itsytv-core](https://github.com/marcothuemmler/itsytv-core) fork through Swift Package Manager.

```text
.
├── AppIcon.icon/                 # Icon Composer application icon
├── Signing.xcconfig              # Shared signing configuration
├── TVRemoteApp.xcodeproj/
├── TVRemoteApp/
│   ├── Assets.xcassets/          # Menu bar and other image assets
│   ├── Remote/                   # Remote panel, gestures, navigation and controls
│   ├── Playback/                 # Now Playing, commands and playback timeline
│   ├── Keyboard/                 # Text input panel and keyboard notifications
│   ├── TVRemoteAppApp.swift      # Menu bar scene
│   ├── TVRemoteAppDelegate.swift # Lifecycle and preferred-device restoration
│   ├── TVAppLauncher.swift       # App browser and favorites shelf
│   ├── TVFavoriteApps.swift      # Favorites persistence logic
│   ├── TVPairingWindow.swift     # PIN pairing interface
│   ├── TVPairingCode.swift       # PIN normalization
│   └── LoginItemSettings.swift   # Launch at login
└── TVRemoteAppTests/             # Swift Testing unit tests
```

### Run the tests

In Xcode, select the `TVRemoteApp` scheme and press **⌘U**. Alternatively, from the project root:

```sh
xcodebuild test \
  -project TVRemoteApp.xcodeproj \
  -scheme TVRemoteApp \
  -destination 'platform=macOS'
```

The test suite covers playback timeline calculations, favorites persistence and migration, pairing-code normalization, and keyboard navigation state management, including held buttons, repeat events, focus loss, and device switching. The shared test scheme disables normal device scanning and keyboard notification startup during debug unit tests and enables code coverage.

### Automated builds and releases

GitHub Actions runs the unit tests, builds a universal application, verifies its version, architectures, and code signature, and packages it into a DMG with a SHA-256 checksum. `Version.xcconfig` sets the version for local and CI builds. GitHub Actions uses its run number as the bundle build number.

A pushed version tag such as `v0.5.0` triggers the release workflow. It checks the tag against `Version.xcconfig` and uses `release-notes/v<version>.md` as the GitHub pre-release description. Manual workflow runs produce downloadable build artifacts.

See the [Actions page](https://github.com/marcothuemmler/tvremote-macos/actions) for build results.

## Acknowledgments

TV Remote builds on the work of [Nick Ustinov](https://github.com/nickustinov) and the [ItsytvCore](https://github.com/nickustinov/itsytv-core) project, which provides the underlying Apple TV communication layer. This application uses a [fork of ItsytvCore](https://github.com/marcothuemmler/itsytv-core) and provides its own macOS remote interface and interaction features.

See also [Itsytv for macOS](https://github.com/nickustinov/itsytv-macos), the original macOS application in the Itsytv ecosystem.

## License

TV Remote for macOS is released under the [MIT License](LICENSE). ItsytvCore and other open-source dependencies are distributed under their respective licenses.

---

<p align="center">An independent project, not affiliated with or endorsed by Apple Inc.</p>
