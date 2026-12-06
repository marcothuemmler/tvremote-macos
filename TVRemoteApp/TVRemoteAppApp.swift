import SwiftUI

@main
@MainActor
struct TVRemoteApp: App {
    @NSApplicationDelegateAdaptor(TVRemoteAppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            TVRemotePanel(appDelegate: appDelegate)
        } label: {
            Image("MenuBarRemote")
                .renderingMode(.template)
                .accessibilityLabel(Text("TV Remote"))
        }
        .menuBarExtraStyle(.window)
    }
}
