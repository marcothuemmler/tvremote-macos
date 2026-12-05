import AppKit
import ItsytvCore
import Testing
@testable import TVRemoteApp

@MainActor
struct TVKeyboardShortcutTests {
    @Test func commandKOpensAndClosesKeyboardAcrossWindows() async throws {
        let device = TestDevice()
        let keyboard = TVTextInputPanel()
        let remoteWindow = TestRemoteWindow(
            contentRect: NSRect(x: 0, y: 0, width: 160, height: 80),
            styleMask: [.titled, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        remoteWindow.isReleasedWhenClosed = false
        keyboard.popoverWindow = remoteWindow
        defer {
            keyboard.dismiss()
            remoteWindow.close()
        }

        let open = try commandK(in: remoteWindow)
        #expect(keyboard.handleRemoteKeyboardShortcut(open, for: device, beforePresent: {}) === open)
        remoteWindow.acceptsKeyboardShortcuts = true
        #expect(keyboard.handleRemoteKeyboardShortcut(open, for: device, beforePresent: {}) == nil)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.async { continuation.resume() }
        }

        try #require(keyboard.isPresented)
        let keyboardWindow = try #require(NSApplication.shared.windows.first { $0.delegate === keyboard })
        try #require(keyboardWindow !== remoteWindow)
        #expect(keyboardWindow.firstResponder is NSTextView)

        let repeatEvent = try commandK(in: keyboardWindow, isRepeat: true)
        #expect(keyboardWindow.performKeyEquivalent(with: repeatEvent))
        #expect(keyboard.isPresented)

        let close = try commandK(in: keyboardWindow)
        #expect(keyboardWindow.performKeyEquivalent(with: close))
        #expect(!keyboard.isPresented)
        #expect(device.resetCount == 1)
    }

    private func commandK(in window: NSWindow, isRepeat: Bool = false) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "k",
            charactersIgnoringModifiers: "k",
            isARepeat: isRepeat,
            keyCode: 40
        ))
    }

    private final class TestRemoteWindow: NSPanel {
        var acceptsKeyboardShortcuts = false

        override var isVisible: Bool { true }
        override var isKeyWindow: Bool { acceptsKeyboardShortcuts }
    }

    private final class TestDevice: TVTextInputDevice {
        let connectionStatus: ConnectionStatus = .connected
        let connectedDeviceID: String? = "keyboard-shortcut-test"
        let connectedDeviceName: String? = "Test Apple TV"
        let keyboardFocused = true
        private(set) var resetCount = 0

        func updateRemoteText(_ text: String) {}

        func resetTextInputState() {
            resetCount += 1
        }
    }
}
