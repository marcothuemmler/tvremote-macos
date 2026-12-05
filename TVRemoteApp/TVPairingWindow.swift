import AppKit
import SwiftUI
import ItsytvCore

@MainActor
final class TVPairingWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var onCancel: (() -> Void)?
    private(set) var hasLivePrompt = false

    func present(
        deviceName: String?,
        remote: AppleTVManager? = nil,
        onCancel: (() -> Void)? = nil,
        onConnected: (() -> Void)? = nil
    ) {
        if let window {
            if hasLivePrompt || remote == nil {
                bringForward(window)
                return
            }
            dismiss()
        }

        let window = TVPairingPanel(
            contentRect: NSRect(origin: .zero, size: TVPairingPrompt.panelSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let title = remote == nil ? String(localized: "Pairing Preview") : String(localized: "Pair Apple TV")
        window.title = deviceName.map { "\(title) · \($0)" } ?? title
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: TVPairingPrompt(
            deviceName: deviceName,
            remote: remote,
            onClose: { [weak self] in self?.window?.close() },
            onComplete: { [weak self] in
                onConnected?()
                self?.dismiss()
            }
        ))

        self.window = window
        self.onCancel = onCancel
        hasLivePrompt = remote != nil
        placeOnCurrentDisplay(window)
        bringForward(window)
    }

    func dismiss() {
        onCancel = nil
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing === window else { return }
        let cancel = onCancel
        onCancel = nil
        window = nil
        hasLivePrompt = false
        cancel?()
    }

    private func placeOnCurrentDisplay(_ window: NSWindow) {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) else {
            window.center()
            return
        }

        let area = screen.visibleFrame
        window.setFrameOrigin(NSPoint(
            x: area.midX - window.frame.width / 2,
            y: area.midY - window.frame.height / 2
        ))
    }

    private func bringForward(_ window: NSWindow) {
        // Let the menu action finish before the panel takes keyboard focus.
        DispatchQueue.main.async { [weak self, weak window] in
            guard let window, self?.window === window else { return }
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }
}

private final class TVPairingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private struct TVPairingPrompt: View {
    static let panelSize = NSSize(width: 300, height: 166)

    let deviceName: String?
    let remote: AppleTVManager?
    let onClose: () -> Void
    let onComplete: () -> Void

    @State private var code = ""
    @State private var isPairing = false
    @FocusState private var codeFocused: Bool

    private var digitsOnly: Binding<String> {
        Binding(
            get: { code },
            set: { value in
                code = TVPairingCode.normalize(value)
            }
        )
    }

    private var failure: Text? {
        switch remote?.connectionStatus {
        case .error(let message): Text(verbatim: message)
        case .disconnected: Text("The connection to Apple TV closed. Select the TV again to retry.")
        case .localNetworkDenied: Text("Allow TV Remote under System Settings → Privacy & Security → Local Network.")
        default: nil
        }
    }

    private var heading: Text {
        if failure != nil { return Text("Couldn’t Pair") }

        guard let name = deviceName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return Text("Pair Apple TV") }
        return Text("Pair \(name)", comment: "The placeholder is the Apple TV device name.")
    }

    var body: some View {
        let surface = RoundedRectangle(cornerRadius: 16)

        VStack(spacing: 12) {
            VStack(spacing: 4) {
                heading
                    .font(.headline)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)

                (failure ?? Text("Enter the code shown on your TV."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(failure == nil ? 2 : 3)
            }

            if let failure {
                Button("Close", action: onClose)
                    .keyboardShortcut(.defaultAction)
                    .help(failure)
            } else {
                codeEntry

                HStack(spacing: 8) {
                    Button("Cancel", action: onClose)
                        .keyboardShortcut(.cancelAction)

                    Button(isPairing ? "Pairing…" : "Pair", action: pair)
                        .keyboardShortcut(.defaultAction)
                        .disabled(isPairing || code.count != TVPairingCode.length)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(width: Self.panelSize.width, height: Self.panelSize.height)
        .background(.regularMaterial, in: surface)
        .overlay {
            surface.strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .defaultFocus($codeFocused, true)
        .task { codeFocused = true }
        .onExitCommand(perform: onClose)
        .onChange(of: remote?.connectionStatus) { _, status in
            if status == .connected { onComplete() }
        }
    }

    private var codeEntry: some View {
        let digits = Array(code)
        let activeIndex = min(digits.count, TVPairingCode.length - 1)

        return ZStack {
            HStack(spacing: 8) {
                ForEach(0..<TVPairingCode.length, id: \.self) { index in
                    let shape = RoundedRectangle(cornerRadius: 9)
                    let isActive = codeFocused && !isPairing && index == activeIndex

                    Text(index < digits.count ? String(digits[index]) : "")
                        .font(.system(size: 24, weight: .semibold, design: .monospaced))
                        .frame(width: 42, height: 46)
                        .background(Color.primary.opacity(0.065), in: shape)
                        .overlay {
                            shape.strokeBorder(
                                isActive ? Color.accentColor : Color.primary.opacity(0.13),
                                lineWidth: isActive ? 1.5 : 1
                            )
                        }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // The boxes mirror one edit field so paste and deletion work across the PIN.
            // Keep the editor title and prompt empty. VoiceOver gets its label separately.
            TextField(text: digitsOnly, prompt: Text(verbatim: "")) {
                Text(verbatim: "")
            }
                .textFieldStyle(.plain)
                .foregroundStyle(Color.clear)
                .tint(.clear)
                .frame(width: 192, height: 46)
                .accessibilityLabel(Text("Four-digit pairing code"))
                .focused($codeFocused)
                .focusEffectDisabled()
                .disabled(isPairing)
                .onSubmit(pair)
        }
    }

    private func pair() {
        guard !isPairing, code.count == TVPairingCode.length else { return }
        guard let remote else {
            onComplete()
            return
        }
        guard remote.connectionStatus == .pairing else { return }
        isPairing = true
        remote.submitPIN(code)
    }
}
