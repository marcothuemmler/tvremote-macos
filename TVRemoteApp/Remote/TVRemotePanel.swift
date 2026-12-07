import AppKit
import Combine
import SwiftUI
import ItsytvCore
import ServiceManagement

@MainActor
struct TVRemotePanel: View {
    @ObservedObject private var appDelegate: TVRemoteAppDelegate
    private let isShortcutPanel: Bool

    @AppStorage("appleTVRemoteNavigationMode") private var navigationMode = RemoteNavigationMode.touchpad
    @FocusState private var navigationFocused: Bool
    @State private var showsKeyboardNavigationFocus = false
    @State private var keyboardInput = RemoteKeyboardInput()
    @State private var keyboardEventMonitor: Any?
    @State private var pendingPlaybackToggle: PendingPlaybackToggle?

    @AppStorage("appleTVRemoteShowsAppsAndFavorites") private var showsAppsAndFavorites = true
    @AppStorage("appleTVRemoteShowsNowPlaying") private var showsNowPlaying = true
    @AppStorage("appleTVRemoteShowsVolumeControls") private var showsVolumeControls = true
    @AppStorage(TVRemoteAppDelegate.preferredDeviceIDKey) private var preferredDeviceID = ""
    @AppStorage("preferredAppleTVName") private var preferredDeviceName = ""
    @AppStorage("hasUsedAppleTVRemotePad") private var hasUsedRemotePad = false
    @AppStorage("appleTVRemotePadHintVisibility") private var padHintVisibility = PadHintVisibility.firstUse
    @AppStorage("appleTVRemoteSwipeSensitivity") private var swipeSensitivity = SwipeSensitivity.standard
    @AppStorage("appleTVRemotePadHeight") private var padHeight = PadHeight.standard
    @AppStorage("appleTVRemoteShowsPadClickHighlight") private var showsPadClickHighlight = true
    @AppStorage("appleTVRemoteInvertHorizontalSwipes") private var invertsHorizontalSwipes = false
    @AppStorage("appleTVRemoteInvertVerticalSwipes") private var invertsVerticalSwipes = false

    private var remote: AppleTVManager { appDelegate.remote }
    private var textInputPanel: TVTextInputPanel { appDelegate.textInputPanel }
    private var shortcuts: TVRemoteShortcutController { appDelegate.shortcutController }
    private var pairingWindow: TVPairingWindow { appDelegate.pairingWindow }
    private var window: NSWindow? {
        isShortcutPanel ? shortcuts.shortcutWindow : shortcuts.popoverWindow
    }
    private var isKey: Bool {
        guard let window else { return false }
        return shortcuts.activeRemoteWindow === window && window.isKeyWindow
    }
    private var loginItems: LoginItemSettings { appDelegate.loginItems }
    private var playback: TVPlaybackControls { TVPlaybackControls(remote: remote) }
    private var showsVolumeFooter: Bool { showsVolumeControls && isConnected }
    private let navigationShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    private let primarySideButtonDiameter: CGFloat = 52

    private struct PendingPlaybackToggle: Identifiable {
        let id = UUID()
        let isPlaying: Bool?
    }

    init(appDelegate: TVRemoteAppDelegate, isShortcutPanel: Bool = false) {
        _appDelegate = ObservedObject(wrappedValue: appDelegate)
        self.isShortcutPanel = isShortcutPanel
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                header

                remoteContent
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, showsVolumeFooter ? 8 : 16)

            if showsVolumeFooter {
                TVVolumeFooter(remote: remote)
                    .id(remote.connectedDeviceID)
            }
        }
        .frame(width: 312)
        .defaultFocus($navigationFocused, true)
        .background {
            if isShortcutPanel {
                let shape = RoundedRectangle(cornerRadius: 16)
                shape.fill(.regularMaterial)
                    .overlay { shape.strokeBorder(Color.primary.opacity(0.16), lineWidth: 1) }
                    .allowsHitTesting(false)
            } else {
                TVRemotePopoverWindowReader(controller: shortcuts)
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            appDelegate.restoreLegacySelectionIfNeeded()
            if keyboardEventMonitor == nil {
                keyboardEventMonitor = NSEvent.addLocalMonitorForEvents(
                    matching: [.keyDown, .keyUp],
                    handler: handleKeyboardEvent
                )
            }
        }
        .onChange(of: remote.connectionStatus, initial: true) { _, status in
            if status != .connected {
                keyboardInput.releaseAll(remote: remote)
                pendingPlaybackToggle = nil
            }
            switch status {
            case .pairing:
                if !pairingWindow.hasLivePrompt { showPairingWindow() }
            case .connected:
                rememberConnectedDevice()
                if isKey { navigationFocused = true }
            default:
                break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { event in
            guard let window = event.object as? NSWindow,
                  window === self.window else { return }
            if !isShortcutPanel { shortcuts.menuBarPopoverBecameKey(window) }
            if isConnected { navigationFocused = true }
            appDelegate.keyboardNotifications.remoteBecameKey()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { event in
            guard let window = event.object as? NSWindow,
                  window === self.window else { return }
            showsKeyboardNavigationFocus = false
            keyboardInput.releaseAll(remote: remote)
        }
        .onChange(of: navigationFocused) { _, focused in
            if !focused {
                showsKeyboardNavigationFocus = false
                keyboardInput.releaseAll(remote: remote)
            }
        }
        .onChange(of: navigationMode) { _, _ in
            keyboardInput.releaseAll(remote: remote)
            if isConnected && isKey { navigationFocused = true }
        }
        .onChange(of: remote.connectedDeviceID) { _, _ in
            keyboardInput.releaseAll(remote: remote)
            textInputPanel.resetKeyboardFocus()
            pendingPlaybackToggle = nil
        }
        .onChange(of: playback.reportedIsPlaying) { _, isPlaying in
            guard let pendingPlaybackToggle else { return }
            if isPlaying == nil || pendingPlaybackToggle.isPlaying == nil || isPlaying == pendingPlaybackToggle.isPlaying {
                self.pendingPlaybackToggle = nil
            }
        }
        .task(id: pendingPlaybackToggle?.id) {
            await reconcilePlaybackToggle()
        }
        .onDisappear {
            if let keyboardEventMonitor {
                NSEvent.removeMonitor(keyboardEventMonitor)
                self.keyboardEventMonitor = nil
            }
            keyboardInput.releaseAll(remote: remote)
            pendingPlaybackToggle = nil
        }
    }

    @ViewBuilder
    private var remoteContent: some View {
        switch remote.connectionStatus {
        case .disconnected:
            if appDelegate.restoreState == .timedOut {
                connectionPlaceholder(
                    "Apple TV hasn’t appeared yet",
                    showsProgress: false,
                    actionTitle: "Retry",
                    action: appDelegate.refreshDiscovery
                )
            } else if appDelegate.restoreState == .searching {
                connectionPlaceholder(
                    "Reconnecting…",
                    showsProgress: true,
                    actionTitle: "Cancel",
                    action: appDelegate.cancelRestore
                )
            } else if remote.discoveredDevices.isEmpty {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Looking for Apple TVs…")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            } else {
                Text("Choose an Apple TV above.")
                    .foregroundStyle(.secondary)
            }
        case .connecting:
            connectionPlaceholder("Connecting…", showsProgress: true, actionTitle: "Cancel", action: disconnectAndScan)
        case .pairing:
            connectionPlaceholder("Pairing with Apple TV", showsProgress: false, actionTitle: "Show Pairing Window", action: showPairingWindow)
        case .connected:
            connectedControls
        case .localNetworkDenied:
            Text("Allow TVRemoteApp in System Settings → Privacy & Security → Local Network.")
        case .error(let message):
            Text(message)
                .foregroundStyle(.secondary)
        }
    }

    private func connectionPlaceholder(
        _ message: LocalizedStringResource,
        showsProgress: Bool,
        actionTitle: LocalizedStringResource,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 12) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    if showsProgress { ProgressView().controlSize(.small) }
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Button(actionTitle, action: action)
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity)
            .frame(height: padHeight.points + 38)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))

            primaryControls
                .disabled(true)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var header: some View {
        let controlHeight: CGFloat = 36

        return HStack(spacing: 8) {
            Button {
                remote.toggleMute()
            } label: {
                RemoteKeyFace(symbol: "speaker.slash", height: controlHeight)
                    .frame(width: controlHeight)
            }
            .buttonStyle(RemoteKeyButtonStyle())
            .disabled(!isConnected || !remote.mrpManager.isConnected)
            .accessibilityLabel("Mute or unmute")
            .help("Mute or unmute")

            TVDevicePicker(title: devicePickerTitle, height: controlHeight) {
                deviceMenu
            }

            TVPowerControl(remote: remote, size: controlHeight)
        }
    }

    @ViewBuilder
    private var deviceMenu: some View {
        ForEach(remote.discoveredDevices.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }) { device in
            Button {
                guard remote.connectedDeviceID != device.id || !isConnected else { return }
                connect(to: device)
            } label: {
                if remote.connectedDeviceID == device.id {
                    Label(device.name, systemImage: "checkmark")
                } else {
                    Text(device.name)
                }
            }
        }

        if !remote.discoveredDevices.isEmpty { Divider() }

        Button("Refresh Devices", action: appDelegate.refreshDiscovery)

        if remote.connectedDeviceID != nil {
            Button("Disconnect", action: disconnectAndScan)
        }

        if let target = forgetTarget {
            Button("Forget Apple TV…", role: .destructive) {
                confirmForgetting(id: target.id, name: target.name)
            }
            .disabled(remote.connectionStatus == .pairing)
        }

        Divider()

        Button("Apple TV Keyboard", action: toggleTextEditor)
            .keyboardShortcut("k", modifiers: .command)
            .disabled(!isConnected)

        settingsMenu

        #if DEBUG
        Divider()
        Button(appDelegate.showsPlaybackDiagnostics ? "Hide Playback Diagnostics" : "Show Playback Diagnostics") {
            appDelegate.showsPlaybackDiagnostics.toggle()
        }
        .disabled(!isConnected)
        #endif

        Divider()

        Button("Quit TV Remote", action: quitApp)
    }

    private var settingsMenu: some View {
        Menu("Settings") {
            Toggle(
                "Launch at Login",
                isOn: Binding(get: { loginItems.isEnabled }, set: loginItems.setEnabled)
            )
            .disabled(!loginItems.canSetEnabled)

            if loginItems.status == .requiresApproval {
                Button("Approve in Login Items…", action: loginItems.openSystemSettings)
            } else if let loginItemError = loginItems.errorMessage {
                Text("Couldn’t update Launch at Login")
                    .help(loginItemError)
                Button("Open Login Items…", action: loginItems.openSystemSettings)
            }

            Divider()
            Toggle("Show Apps & Favorites", isOn: $showsAppsAndFavorites)
            Toggle("Show Now Playing", isOn: $showsNowPlaying)
            Toggle("Show Volume Controls", isOn: $showsVolumeControls)

            Divider()
            Button("Global Keyboard Shortcut…", action: shortcuts.configureShortcut)
            Toggle("Keyboard Notifications", isOn: keyboardNotificationsEnabled)
            if appDelegate.keyboardNotifications.isEnabled,
               appDelegate.keyboardNotifications.needsSystemPermission {
                Text("Allow TV Remote in System Settings → Notifications")
            }

            Divider()
            Picker("Navigation Mode", selection: $navigationMode) {
                ForEach(RemoteNavigationMode.allCases, id: \.self) { option in
                    Text(option.label).tag(option)
                }
            }
            Picker("Swipe Pad Hint", selection: $padHintVisibility) {
                ForEach(PadHintVisibility.allCases, id: \.self) { option in
                    Text(option.label).tag(option)
                }
            }
            Picker("Swipe Sensitivity", selection: $swipeSensitivity) {
                ForEach(SwipeSensitivity.allCases, id: \.self) { option in
                    Text(option.label).tag(option)
                }
            }
            Picker("Touch Area Height", selection: $padHeight) {
                ForEach(PadHeight.allCases, id: \.self) { option in
                    Text(option.label).tag(option)
                }
            }
            Divider()
            Toggle("Touchpad Click Highlight", isOn: $showsPadClickHighlight)
            Toggle("Invert Horizontal Swipes", isOn: $invertsHorizontalSwipes)
            Toggle("Invert Vertical Swipes", isOn: $invertsVerticalSwipes)
        }
    }

    private var keyboardNotificationsEnabled: Binding<Bool> {
        Binding(
            get: { appDelegate.keyboardNotifications.isEnabled },
            set: { appDelegate.keyboardNotifications.setEnabled($0) }
        )
    }

    private var isConnected: Bool {
        remote.connectionStatus == .connected
    }

    private var devicePickerTitle: Text {
        if let connectedName = remote.connectedDeviceName { return Text(verbatim: connectedName) }
        return preferredDeviceName.isEmpty ? Text("Choose an Apple TV") : Text(verbatim: preferredDeviceName)
    }

    private var forgetTarget: (id: String, name: String)? {
        let savedID = preferredDeviceID.isEmpty ? nil : preferredDeviceID
        guard let id = remote.connectedDeviceID ?? remote.lastConnectedDeviceID ?? savedID else { return nil }
        let name = remote.discoveredDevices.first { $0.id == id }?.name
            ?? (id == preferredDeviceID && !preferredDeviceName.isEmpty ? preferredDeviceName : id)
        return (id, name)
    }

    private func confirmForgetting(id: String, name: String) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Forget \(name)?", comment: "Confirm removing an Apple TV. The placeholder is the device name.")
        alert.informativeText = String(localized: "This removes the saved pairing from this Mac. Connecting again will require a new PIN.")
        alert.addButton(withTitle: String(localized: "Cancel")).keyEquivalent = "\u{1b}"
        let forget = alert.addButton(withTitle: String(localized: "Forget"))
        forget.keyEquivalent = ""
        forget.hasDestructiveAction = true

        NSApp.activate()
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        do {
            try remote.forgetPairing(for: id)
            appDelegate.cancelRestore()
            if preferredDeviceID == id {
                preferredDeviceID = ""
                preferredDeviceName = ""
            }
        } catch {
            let failure = NSAlert()
            failure.alertStyle = .warning
            failure.messageText = String(localized: "Couldn’t forget \(name)", comment: "The placeholder is the Apple TV device name.")
            failure.informativeText = String(localized: "Check that the login Keychain is unlocked, then try again.")
            failure.runModal()
        }
    }

    private func connect(to device: AppleTVDevice) {
        keyboardInput.releaseAll(remote: remote)
        pairingWindow.dismiss()
        textInputPanel.resetKeyboardFocus()
        appDelegate.cancelRestore()
        remote.connect(to: device)
    }

    private func rememberConnectedDevice() {
        guard let id = remote.connectedDeviceID,
              let name = remote.connectedDeviceName else { return }
        preferredDeviceID = id
        preferredDeviceName = name
    }

    private func showPairingWindow() {
        textInputPanel.dismiss()
        pairingWindow.present(
            deviceName: remote.connectedDeviceName,
            remote: remote,
            onCancel: disconnectAndScan,
            onConnected: rememberConnectedDevice
        )
    }

    private func quitApp() {
        keyboardInput.releaseAll(remote: remote)
        appDelegate.cancelRestore()
        pairingWindow.dismiss()
        textInputPanel.dismiss()
        remote.stopScanning()
        remote.disconnect()
        NSApp.terminate(nil)
    }

    private func disconnectAndScan() {
        keyboardInput.releaseAll(remote: remote)
        textInputPanel.resetKeyboardFocus()
        appDelegate.cancelRestore()
        pairingWindow.dismiss()
        remote.disconnect()
        remote.stopScanning()
        remote.startScanning()
    }

    private func showTextEditor() {
        textInputPanel.present(
            for: remote,
            beforePresent: appDelegate.keyboardNotifications.clearNotification
        )
    }

    private func toggleTextEditor() {
        textInputPanel.togglePresentation(
            for: remote,
            beforePresent: appDelegate.keyboardNotifications.clearNotification
        )
    }

    private func handleKeyboardEvent(_ event: NSEvent) -> NSEvent? {
        guard isConnected, isKey, let window, event.window === window else { return event }
        if event.type == .keyUp {
            return keyboardInput.handleVolumeKey(event, remote: remote) ? nil : event
        }
        if !textInputPanel.isPresented, !(window.firstResponder is NSTextView),
           keyboardInput.handleVolumeKey(event, remote: remote) {
            return nil
        }

        if let characters = event.charactersIgnoringModifiers,
           characters == "\t" || characters == "\u{19}",
           event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            showsKeyboardNavigationFocus = true
        }

        // The device menu's shortcut is only available while the menu is open.
        return textInputPanel.handleRemoteKeyboardShortcut(
            event,
            for: remote,
            beforePresent: appDelegate.keyboardNotifications.clearNotification
        )
    }

    private var connectedControls: some View {
        let showsJumpButtons = pendingPlaybackToggle?.isPlaying ?? playback.jumpButtonVisibility.showsButtons

        return Group {
            VStack(spacing: 0) {
                navigationArea
                    .focusable(interactions: .edit)
                    .focused($navigationFocused)
                    .focusEffectDisabled()
                    .overlay {
                        if navigationFocused && showsKeyboardNavigationFocus {
                            navigationShape.inset(by: 3)
                                .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .onKeyPress(keys: RemoteKeyboardMapping.keys, phases: .all) { press in
                        guard navigationFocused, isKey,
                              !textInputPanel.isPresented else { return .ignored }
                        let result = keyboardInput.handle(press, remote: remote, onPlaybackToggle: playbackToggleRequested)
                        if press.phase == .down && result == .handled {
                            showsKeyboardNavigationFocus = true
                        }
                        return result
                    }
                    .onAppear {
                        if isKey { navigationFocused = true }
                    }

                TVPlaybackShortcuts(playback: playback, showsButtons: showsJumpButtons)
            }
            .background {
                ZStack {
                    navigationShape.fill(.quaternary)
                    if navigationMode == .touchpad {
                        touchpadInput
                            .clipShape(navigationShape)
                    }
                }
            }

            primaryControls

            if showsAppsAndFavorites {
                TVAppLauncher(remote: remote)
            }

            if showsNowPlaying {
                TVNowPlaying(playback: playback)
            }

            #if DEBUG
            if appDelegate.showsPlaybackDiagnostics {
                TVPlaybackDiagnostics(playback: playback)
            }
            #endif
        }
        .id(remote.connectedDeviceID)
    }

    private var primaryControls: some View {
        let keyboardAvailable = isConnected && remote.keyboardFocused

        return HStack(spacing: 0) {
            control(
                keyboardAvailable ? "Open Apple TV keyboard" : "Play or pause",
                symbol: keyboardAvailable ? "keyboard" : "playpause"
            ) {
                if keyboardAvailable {
                    showTextEditor()
                } else {
                    remote.pressButton(.playPause)
                    playbackToggleRequested()
                }
            }

            Spacer(minLength: 12)
            BackControl(remote: remote)
            Spacer(minLength: 12)

            control("TV / Home", symbol: "tv") {
                remote.pressButton(.home)
            }
        }
        .padding(.horizontal, TVPlaybackShortcuts.sideButtonCenterInset - primarySideButtonDiameter / 2)
        .padding(.top, 6)
    }

    private func playbackToggleRequested() {
        guard playback.player.isConnected else { return }
        let isPlaying = pendingPlaybackToggle?.isPlaying ?? playback.reportedIsPlaying
        pendingPlaybackToggle = PendingPlaybackToggle(isPlaying: isPlaying.map { !$0 })
    }

    private func reconcilePlaybackToggle() async {
        guard let pendingPlaybackToggle else { return }
        do {
            // Give the Play/Pause click time to finish before asking for fresh state.
            try await Task.sleep(for: .milliseconds(200))
            guard self.pendingPlaybackToggle?.id == pendingPlaybackToggle.id else { return }
            playback.player.refreshNowPlaying()
            try await Task.sleep(for: .seconds(1))
            if self.pendingPlaybackToggle?.id == pendingPlaybackToggle.id {
                self.pendingPlaybackToggle = nil
            }
        } catch { /* The toggle was confirmed, replaced, or the panel closed. */ }
    }

    @ViewBuilder
    private var navigationArea: some View {
        switch navigationMode {
        case .directional:
            RemoteDirectionalPad(remote: remote, height: padHeight.points, onInteraction: focusNavigationFromPointer)
        case .touchpad:
            Text("Swipe to navigate · Click to select")
                .font(.caption)
                .foregroundStyle(.secondary)
                .opacity(showsPadHint ? 1 : 0)
                .accessibilityHidden(true)
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: padHeight.points, alignment: .bottomLeading)
                .overlay {
                    Color.clear
                        .contentShape(.accessibility, Rectangle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Touchpad")
                        .accessibilityHint("Select")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { remote.pressButton(.select) }
                        .accessibilityActions {
                            Button("Up") { remote.pressButton(.up) }
                            Button("Right") { remote.pressButton(.right) }
                            Button("Down") { remote.pressButton(.down) }
                            Button("Left") { remote.pressButton(.left) }
                        }
                }
                .allowsHitTesting(false)
        }
    }

    private var touchpadInput: some View {
        RemotePad(
            sensitivity: swipeSensitivity.multiplier,
            showsClickHighlight: showsPadClickHighlight,
            invertsHorizontalSwipes: invertsHorizontalSwipes,
            invertsVerticalSwipes: invertsVerticalSwipes,
            onSelect: {
                focusNavigationFromPointer()
                markPadUsed()
                remote.pressButton(.select)
            },
            onTouchBegan: {
                showsKeyboardNavigationFocus = false
                remote.touchBegan()
            },
            onTouchMoved: { translation in
                if max(abs(translation.x), abs(translation.y)) >= 4 {
                    markPadUsed()
                }
                remote.touchMoved(translation: translation)
            },
            onTouchEnded: { translation, velocity in
                remote.touchEnded(translation: translation, velocity: velocity)
            }
        )
    }

    private func focusNavigationFromPointer() {
        showsKeyboardNavigationFocus = false
        navigationFocused = true
    }

    private var showsPadHint: Bool {
        switch padHintVisibility {
        case .firstUse: !hasUsedRemotePad
        case .always: true
        case .never: false
        }
    }

    private func markPadUsed() {
        guard !hasUsedRemotePad else { return }
        hasUsedRemotePad = true
    }

    private func control(_ title: LocalizedStringResource, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            RemoteKeyFace(symbol: symbol, height: primarySideButtonDiameter, symbolSize: 14, symbolWeight: .regular)
                .frame(width: primarySideButtonDiameter)
        }
        .buttonStyle(RemoteKeyButtonStyle(shape: Circle()))
        .accessibilityLabel(title)
        .help(title)
    }
}
