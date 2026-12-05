import AppKit
import Observation
import SwiftUI
import ItsytvCore

@MainActor
protocol TVTextInputDevice: AnyObject {
    var connectionStatus: ConnectionStatus { get }
    var connectedDeviceID: String? { get }
    var connectedDeviceName: String? { get }
    var keyboardFocused: Bool { get }

    func updateRemoteText(_ text: String)
    func resetTextInputState()
}

extension AppleTVManager: TVTextInputDevice {}

@MainActor
@Observable
final class TVTextInputPanel: NSObject, NSWindowDelegate {
    private(set) var isPresented = false

    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private weak var remote: (any TVTextInputDevice)?
    @ObservationIgnored private var deviceID: String?
    @ObservationIgnored weak var popoverWindow: NSWindow?
    @ObservationIgnored private var hasPresentedForFocus = false

    var isRemoteKey: Bool {
        popoverWindow?.isVisible == true && popoverWindow?.isKeyWindow == true
    }

    func updateKeyboardFocus(for remote: any TVTextInputDevice) {
        guard remote.keyboardFocused else {
            hasPresentedForFocus = false
            return
        }
        guard !hasPresentedForFocus, remote.connectionStatus == .connected,
              isRemoteKey else { return }
        hasPresentedForFocus = true
        if !isPresented { present(for: remote) }
    }

    func resetKeyboardFocus() {
        hasPresentedForFocus = false
        dismiss()
    }

    func handleRemoteKeyboardShortcut(
        _ event: NSEvent,
        for remote: any TVTextInputDevice,
        beforePresent: () -> Void
    ) -> NSEvent? {
        guard remote.connectionStatus == .connected, isRemoteKey,
              event.window === popoverWindow, event.isTVKeyboardShortcut else { return event }

        if !event.isARepeat { togglePresentation(for: remote, beforePresent: beforePresent) }
        return nil
    }

    func togglePresentation(for remote: any TVTextInputDevice, beforePresent: () -> Void) {
        if isPresented {
            dismiss()
        } else {
            present(for: remote, beforePresent: beforePresent)
        }
    }

    func present(for remote: any TVTextInputDevice, beforePresent: () -> Void = {}) {
        guard remote.connectionStatus == .connected,
              let deviceID = remote.connectedDeviceID else { return }
        beforePresent()
        if remote.keyboardFocused { hasPresentedForFocus = true }

        if let panel, self.deviceID == deviceID {
            bringToFront(panel)
            return
        }

        dismiss()
        self.remote = remote
        self.deviceID = deviceID

        let panel = TVKeyboardWindow(
            contentRect: NSRect(x: 0, y: 0, width: 410, height: 62),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        let deviceName = remote.connectedDeviceName ?? "Apple TV"
        panel.title = String(localized: "Apple TV Keyboard · \(deviceName)", comment: "The placeholder is the Apple TV device name.")
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior.insert(.moveToActiveSpace)
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentView = TVKeyboardHostingView(rootView: TVTextInputPanelContent(
            remote: remote,
            deviceID: deviceID,
            deviceName: deviceName,
            onClose: { [weak self] in self?.dismiss() },
            onFocusEnded: { [weak self] in self?.resetKeyboardFocus() }
        ))

        place(panel)
        self.panel = panel
        bringToFront(panel)
    }

    func dismiss() {
        panel?.close()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        guard let keyPanel = notification.object as? NSPanel, keyPanel === panel,
              let field = keyPanel.initialFirstResponder else { return }
        _ = keyPanel.makeFirstResponder(field)
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let keyPanel = notification.object as? NSPanel, keyPanel === panel else { return }

        DispatchQueue.main.async { [weak self, weak keyPanel] in
            guard let self, let keyPanel, self.panel === keyPanel,
                  !keyPanel.isKeyWindow else { return }
            self.dismiss()
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingPanel = notification.object as? NSPanel,
              closingPanel === panel else { return }

        if let remote, remote.connectedDeviceID == deviceID {
            remote.resetTextInputState()
        }
        panel = nil
        remote = nil
        deviceID = nil
        isPresented = false
    }

    private func bringToFront(_ panel: NSPanel) {
        // Let the menu bar click or the keyboard-focus update finish first.
        DispatchQueue.main.async { [weak self, weak panel] in
            guard let self, let panel, self.panel === panel else { return }

            panel.orderFrontRegardless()
            panel.makeKeyAndOrderFront(nil)
            if let field = panel.initialFirstResponder {
                _ = panel.makeFirstResponder(field)
            }
            self.isPresented = panel.isVisible
        }
    }

    private func place(_ panel: NSPanel) {
        let pointer = NSEvent.mouseLocation
        guard let screen = popoverWindow?.screen
            ?? NSScreen.screens.first(where: { $0.frame.contains(pointer) })
            ?? NSScreen.main else {
            panel.center()
            return
        }

        let area = screen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: area.midX - size.width / 2,
            y: area.minY + area.height * 0.69 - size.height / 2
        ))
    }
}

private final class TVKeyboardWindow: NSPanel {
    override var canBecomeKey: Bool { true }
}

extension NSEvent {
    var isTVKeyboardShortcut: Bool {
        type == .keyDown
            && modifierFlags.intersection([.command, .shift, .option, .control]) == .command
            && charactersIgnoringModifiers?.lowercased() == "k"
    }
}

private final class TVKeyboardHostingView: NSHostingView<TVTextInputPanelContent> {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.isTVKeyboardShortcut else { return super.performKeyEquivalent(with: event) }
        if !event.isARepeat { rootView.onClose() }
        return true
    }
}

private struct TVTextInputPanelContent: View {
    let remote: any TVTextInputDevice
    let deviceID: String
    let deviceName: String
    let onClose: () -> Void
    let onFocusEnded: () -> Void
    @State private var text = ""

    private var remoteText: Binding<String> {
        Binding(
            get: { text },
            set: { newText in
                guard remote.connectionStatus == .connected,
                      remote.connectedDeviceID == deviceID,
                      newText != text else { return }
                text = newText
                remote.updateRemoteText(newText)
            }
        )
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "text.cursor")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TVKeyboardTextField(text: remoteText, deviceName: deviceName, onClose: onClose)
                .frame(maxWidth: .infinity)
                .frame(height: 28)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Apple TV keyboard")
        }
        .padding(.horizontal, 15)
        .frame(width: 410, height: 62)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15))
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .onExitCommand(perform: onClose)
        .onChange(of: remote.connectionStatus) { _, status in
            if status != .connected { onClose() }
        }
        .onChange(of: remote.connectedDeviceID) { _, id in
            if id != deviceID { onClose() }
        }
        .onChange(of: remote.keyboardFocused) { wasActive, isActive in
            if wasActive && !isActive { onFocusEnded() }
        }
    }
}

private struct TVKeyboardTextField: NSViewRepresentable {
    @Binding var text: String
    let deviceName: String
    let onClose: () -> Void

    func makeNSView(context: Context) -> Field {
        let field = Field(frame: .zero)
        field.delegate = context.coordinator
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 19)
        field.placeholderString = String(localized: "Type on Apple TV")
        field.setAccessibilityLabel(String(localized: "Type on \(deviceName)", comment: "The placeholder is the Apple TV device name."))
        return field
    }

    func updateNSView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        if field.currentEditor() == nil, field.stringValue != text {
            field.stringValue = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Field: NSTextField {
        override var needsPanelToBecomeKey: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let panel = window as? TVKeyboardWindow else { return }

            panel.initialFirstResponder = self
            if panel.isKeyWindow { _ = panel.makeFirstResponder(self) }
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: TVKeyboardTextField

        init(parent: TVKeyboardTextField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.text = field.currentEditor()?.string ?? field.stringValue
        }

        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            guard commandSelector == #selector(NSResponder.insertNewline(_:))
                    || commandSelector == #selector(NSResponder.cancelOperation(_:)) else { return false }

            parent.onClose()
            return true
        }
    }
}

struct TVRemotePopoverWindowReader: NSViewRepresentable {
    let onResolve: (NSWindow?) -> Void

    func makeNSView(context: Context) -> WindowProbe {
        let view = WindowProbe(frame: .zero)
        view.onResolve = onResolve
        return view
    }

    func updateNSView(_ view: WindowProbe, context: Context) {
        view.onResolve = onResolve
    }

    final class WindowProbe: NSView {
        var onResolve: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            onResolve?(window)
        }
    }
}
