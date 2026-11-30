import Dispatch
import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class LoginItemSettings {
    private(set) var status: SMAppService.Status?
    private(set) var errorMessage: String?
    private var isUpdating = false
    private let serviceQueue = DispatchQueue(label: "org.thuemmler.TVRemoteApp.LoginItemSettings", qos: .userInitiated)

    var isEnabled: Bool {
        status == .enabled || status == .requiresApproval
    }

    var canSetEnabled: Bool {
        status != nil && !isUpdating
    }

    func refresh() {
        serviceQueue.async {
            let status = SMAppService.mainApp.status
            DispatchQueue.main.async {
                self.status = status
            }
        }
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func setEnabled(_ enabled: Bool) {
        guard canSetEnabled else { return }
        isUpdating = true
        errorMessage = nil

        serviceQueue.async {
            let service = SMAppService.mainApp
            var status = service.status
            let alreadyRegistered = status == .enabled || status == .requiresApproval
            var errorMessage: String?

            if enabled != alreadyRegistered {
                do {
                    if enabled {
                        try service.register()
                    } else {
                        try service.unregister()
                    }
                } catch {
                    errorMessage = error.localizedDescription
                }
                status = service.status
            }

            DispatchQueue.main.async { [status, errorMessage] in
                self.status = status
                self.errorMessage = errorMessage
                self.isUpdating = false
            }
        }
    }
}
