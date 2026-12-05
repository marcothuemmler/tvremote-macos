import Foundation
import Observation

@preconcurrency import UserNotifications
import ItsytvCore

@MainActor
@Observable
final class TVKeyboardNotifications: NSObject, UNUserNotificationCenterDelegate {
    private static let preferenceKey = "appleTVRemoteKeyboardNotifications"
    private static let categoryID = "apple-tv-keyboard"
    private static let typeActionID = "type-on-apple-tv"

    private(set) var isEnabled = UserDefaults.standard.bool(forKey: TVKeyboardNotifications.preferenceKey)
    private(set) var needsSystemPermission = false

    private let center = UNUserNotificationCenter.current()
    @ObservationIgnored private weak var remote: AppleTVManager?
    @ObservationIgnored private weak var panel: TVTextInputPanel?
    @ObservationIgnored private var session: Session?
    @ObservationIgnored private var notificationID: String?

    private struct Session {
        let deviceID: String
        let id = UUID().uuidString
    }

    func start(for remote: AppleTVManager, panel: TVTextInputPanel) {
        self.remote = remote
        self.panel = panel

        let type = UNNotificationAction(
            identifier: Self.typeActionID,
            title: String(localized: "Open Keyboard"),
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryID, actions: [type], intentIdentifiers: [], options: []
        )
        center.delegate = self
        center.setNotificationCategories([category])
        observeFocus()
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.preferenceKey)

        if enabled {
            Task { [weak self] in
                guard let self else { return }
                let settings = await self.center.notificationSettings()
                if settings.authorizationStatus == .notDetermined, self.isEnabled {
                    _ = try? await self.center.requestAuthorization(options: [.alert])
                }
                await self.updatePermissionStatus()
            }
        } else {
            clearNotification()
        }
    }

    func remoteBecameKey() {
        if isEnabled {
            Task { [weak self] in await self?.updatePermissionStatus() }
        }
        reconcileFocus()
    }

    func clearNotification() {
        guard let id = notificationID else { return }
        notificationID = nil
        removeNotification(id)
    }

    private var focusedDeviceID: String? {
        guard let remote, remote.connectionStatus == .connected, remote.keyboardFocused else { return nil }
        return remote.connectedDeviceID
    }

    private func observeFocus() {
        guard let remote else { return }

        withObservationTracking {
            _ = remote.connectionStatus
            _ = remote.connectedDeviceID
            _ = remote.keyboardFocused
        } onChange: { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.observeFocus()
            }
        }

        reconcileFocus()
    }

    private func reconcileFocus() {
        guard let remote, let panel else { return }

        guard let deviceID = focusedDeviceID else {
            session = nil
            clearNotification()
            panel.updateKeyboardFocus(for: remote)
            return
        }

        let isNewSession = session?.deviceID != deviceID
        if isNewSession {
            clearNotification()
            session = Session(deviceID: deviceID)
        }

        if panel.isRemoteKey {
            clearNotification()
            panel.updateKeyboardFocus(for: remote)
        } else if isNewSession, isEnabled, !panel.isPresented, let session {
            postNotification(for: session, deviceName: remote.connectedDeviceName)
        }
    }

    private func postNotification(for session: Session, deviceName: String?) {
        notificationID = session.id
        Task { [weak self] in
            guard let self else { return }
            let settings = await self.center.notificationSettings()
            guard self.canPresentNotification(session.id) else { return }
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                self.clearNotification()
                return
            }

            let content = UNMutableNotificationContent()
            content.title = String(localized: "Type on Apple TV")
            if let name = deviceName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                content.body = name
            }
            content.categoryIdentifier = Self.categoryID
            let request = UNNotificationRequest(identifier: session.id, content: content, trigger: nil)
            try? await self.center.add(request)

            // A text field can close while the request is being delivered.
            if !self.canPresentNotification(session.id) {
                self.removeNotification(session.id)
            }
        }
    }

    private func canPresentNotification(_ id: String) -> Bool {
        isEnabled && notificationID == id && focusedDeviceID != nil
            && session?.deviceID == focusedDeviceID && panel?.isRemoteKey == false
            && panel?.isPresented == false
    }

    private func removeNotification(_ id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    private func updatePermissionStatus() async {
        let settings = await center.notificationSettings()
        needsSystemPermission = settings.authorizationStatus == .denied
    }

    private func openFromNotification(id: String, action: String) {
        guard action == Self.typeActionID || action == UNNotificationDefaultActionIdentifier,
              isEnabled, notificationID == id,
              let session, session.id == id, session.deviceID == focusedDeviceID,
              let remote, let panel else { return }

        clearNotification()
        panel.present(for: remote)
    }

    private func presentationOptions(for id: String) -> UNNotificationPresentationOptions {
        canPresentNotification(id) ? [.banner, .list] : []
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let id = notification.request.identifier
        return await presentationOptions(for: id)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let id = response.notification.request.identifier
        let action = response.actionIdentifier
        await openFromNotification(id: id, action: action)
    }
}
