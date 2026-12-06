import AppKit
import Combine
import Observation
import ItsytvCore

@MainActor
final class TVRemoteAppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    enum RestoreState: Equatable {
        case inactive, searching, timedOut
    }

    static let preferredDeviceIDKey = "preferredAppleTVID"

    let remote = AppleTVManager()
    private(set) lazy var shortcutController = TVRemoteShortcutController(appDelegate: self)
    private(set) lazy var textInputPanel = TVTextInputPanel { [weak self] in
        self?.shortcutController.activeRemoteWindow
    }
    let pairingWindow = TVPairingWindow()
    let keyboardNotifications = TVKeyboardNotifications()
    let loginItems = LoginItemSettings()
    @Published private(set) var restoreState = RestoreState.inactive
    #if DEBUG
    @Published var showsPlaybackDiagnostics = false
    #endif

    private var restoreDeviceID: String?
    private var restoreTimeout: Task<Void, Never>?
    private var canRestoreLegacySelection = true
    private var systemSettingsObserver: AnyCancellable?

    #if DEBUG
    private var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["TVREMOTE_UNIT_TESTS"] == "1"
    }
    #endif

    func applicationWillFinishLaunching(_ notification: Notification) {
        #if DEBUG
        guard !isRunningUnitTests else { return }
        #endif
        keyboardNotifications.start(for: remote, panel: textInputPanel)
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcutController.stop()
        keyboardNotifications.clearNotification()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = NSApplication.shared.setActivationPolicy(.accessory)
        #if DEBUG
        guard !isRunningUnitTests else { return }
        #endif
        shortcutController.start()
        loginItems.refresh()
        systemSettingsObserver = NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didDeactivateApplicationNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard application?.bundleIdentifier == "com.apple.systempreferences" else { return }
                self?.loginItems.refresh()
            }
        remote.startScanning()

        if let deviceID = UserDefaults.standard.string(forKey: Self.preferredDeviceIDKey),
           !deviceID.isEmpty {
            canRestoreLegacySelection = false
            beginRestore(deviceID)
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        shortcutController.updateShortcutPanelPlacement()
    }

    func restoreLegacySelectionIfNeeded() {
        guard canRestoreLegacySelection else { return }
        canRestoreLegacySelection = false
        if let deviceID = remote.lastConnectedDeviceID {
            beginRestore(deviceID)
        }
    }

    func refreshDiscovery() {
        if restoreDeviceID != nil { startRestoreTimeout() }
        remote.refreshScanning()
    }

    func cancelRestore() {
        canRestoreLegacySelection = false
        restoreDeviceID = nil
        restoreTimeout?.cancel()
        restoreTimeout = nil
        restoreState = .inactive
    }

    private func beginRestore(_ deviceID: String) {
        restoreDeviceID = deviceID
        startRestoreTimeout()
        restoreWhenDiscovered()
    }

    private func startRestoreTimeout() {
        restoreTimeout?.cancel()
        restoreState = .searching
        restoreTimeout = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(5))
            } catch {
                return
            }
            guard let self, self.restoreDeviceID != nil else { return }
            self.restoreState = .timedOut
        }
    }

    private func restoreWhenDiscovered() {
        guard let deviceID = restoreDeviceID else { return }
        guard remote.connectionStatus == .disconnected else {
            cancelRestore()
            return
        }

        if let device = remote.discoveredDevices.first(where: { $0.id == deviceID }) {
            cancelRestore()
            remote.connect(to: device)
            return
        }

        withObservationTracking {
            _ = remote.discoveredDevices
        } onChange: { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.restoreWhenDiscovered()
            }
        }
    }
}
