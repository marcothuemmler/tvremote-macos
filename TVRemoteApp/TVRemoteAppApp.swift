import SwiftUI

@main
@MainActor
struct TVRemoteApp: App {
    @NSApplicationDelegateAdaptor(TVRemoteAppDelegate.self) private var appDelegate
    @State private var pairingWindow = TVPairingWindow()
    @State private var loginItems = LoginItemSettings()
    @State private var showsPlaybackDiagnostics = false

    var body: some Scene {
        MenuBarExtra {
            TVRemotePanel(
                appDelegate: appDelegate,
                pairingWindow: pairingWindow,
                loginItems: loginItems,
                showsPlaybackDiagnostics: $showsPlaybackDiagnostics
            )
        } label: {
            Image("MenuBarRemote")
                .renderingMode(.template)
                .accessibilityLabel(Text("TV Remote"))
        }
        .menuBarExtraStyle(.window)
    }
}
