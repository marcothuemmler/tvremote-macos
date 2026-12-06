import AppKit
import ItsytvCore
import Testing
@testable import TVRemoteApp

@MainActor
@Suite(.serialized)
struct TVKeyboardShortcutTests {
    @Test func shortcutPanelUsesTheLastPopoverPositionAndCanBeToggledClosed() throws {
        let appDelegate = TVRemoteAppDelegate()
        let controller = appDelegate.shortcutController
        defer { controller.stop() }

        let popover = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 312, height: 480),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        popover.isReleasedWhenClosed = false
        defer { popover.close() }
        popover.center()
        attachPopover(to: controller, in: popover)
        controller.menuBarPopoverBecameKey(popover)

        controller.toggleRemote { _ in false }
        let window = try #require(controller.shortcutWindow)
        #expect(window.isVisible)
        #expect(window.isKeyWindow)
        #expect(window.frame.width > 0 && window.frame.height > 0)
        #expect(window.frame.minX == popover.frame.minX)
        #expect(window.frame.maxY == popover.frame.maxY)

        controller.toggleRemote()
        #expect(!window.isVisible)
        #expect(controller.shortcutWindow == nil)
    }

    @Test func shortcutPanelStaysOnScreenWhenTheOldPositionNoLongerFits() throws {
        let appDelegate = TVRemoteAppDelegate()
        let controller = appDelegate.shortcutController
        defer { controller.stop() }
        let pointer = NSEvent.mouseLocation
        let screen = try #require(NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main)
        let bounds = screen.visibleFrame
        let popover = NSPanel(
            contentRect: NSRect(x: bounds.maxX - 20, y: bounds.midY, width: 312, height: 190),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        popover.isReleasedWhenClosed = false
        defer { popover.close() }
        attachPopover(to: controller, in: popover)
        controller.menuBarPopoverBecameKey(popover)

        controller.toggleRemote { _ in false }
        let window = try #require(controller.shortcutWindow)
        #expect(bounds.contains(window.frame))
        #expect(window.frame.maxX == bounds.maxX)

        popover.orderFrontRegardless()
        #expect(popover.isVisible)
        #expect(controller.activeRemoteWindow === window)

        controller.menuBarPopoverBecameKey(popover)
        #expect(!window.isVisible)
        #expect(controller.activeRemoteWindow === popover)
    }

    @Test func visibleNativePopoverClosesThroughItsPresentationAction() {
        let appDelegate = TVRemoteAppDelegate()
        var openRequests = 0
        let controller = appDelegate.shortcutController
        let popover = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 312, height: 190),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        popover.isReleasedWhenClosed = false
        defer { popover.close() }
        let host = attachPopover(to: controller, in: popover)
        var dismissRequests = 0
        host.dismissPopover = { [weak popover] in
            dismissRequests += 1
            popover?.orderOut(nil)
        }
        popover.orderFrontRegardless()

        controller.toggleRemote { _ in
            openRequests += 1
            return false
        }

        #expect(dismissRequests == 1)
        #expect(!popover.isVisible)
        #expect(openRequests == 0)
        #expect(controller.shortcutWindow == nil)
    }

    @Test func consecutivePressesAlwaysReachTheNativeButtonWhenAvailable() {
        let appDelegate = TVRemoteAppDelegate()
        var presses = 0
        let controller = appDelegate.shortcutController
        let openPopover: (NSScreen?) -> Bool = { _ in
            presses += 1
            return true
        }

        controller.toggleRemote(openMenuBarPopover: openPopover)
        controller.toggleRemote(openMenuBarPopover: openPopover)

        #expect(presses == 2)
        #expect(controller.shortcutWindow == nil)
    }

    @Test func commandKOpensAndClosesKeyboardAcrossWindows() async throws {
        let device = TestDevice()
        let remoteWindow = TestRemoteWindow(
            contentRect: NSRect(x: 0, y: 0, width: 160, height: 80),
            styleMask: [.titled, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        remoteWindow.isReleasedWhenClosed = false
        let keyboard = TVTextInputPanel { remoteWindow }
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

    @discardableResult
    private func attachPopover(
        to controller: TVRemoteShortcutController,
        in window: NSWindow
    ) -> TVRemotePopoverWindowReader.WindowProbe {
        let host = TVRemotePopoverWindowReader.WindowProbe(frame: .zero)
        host.controller = controller
        window.contentView = host
        return host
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
