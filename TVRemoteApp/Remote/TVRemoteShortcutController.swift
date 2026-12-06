import AppKit
import KeyboardShortcuts
import SwiftUI

@MainActor
final class TVRemoteShortcutController: NSObject, NSWindowDelegate {
    private weak var appDelegate: TVRemoteAppDelegate?
    private weak var popoverHost: TVRemotePopoverWindowReader.WindowProbe?
    private(set) var shortcutWindow: NSPanel?
    private var settingsWindow: TVRemoteShortcutSettingsPanel?
    private var lastPopoverFrame: NSRect?
    private var shortcutTask: Task<Void, Never>?

    var popoverWindow: NSWindow? { popoverHost?.window }

    var activeRemoteWindow: NSWindow? {
        if shortcutWindow?.isVisible == true, shortcutWindow?.isKeyWindow == true { return shortcutWindow }
        if popoverWindow?.isVisible == true { return popoverWindow }
        if shortcutWindow?.isVisible == true { return shortcutWindow }
        return nil
    }

    init(appDelegate: TVRemoteAppDelegate) {
        self.appDelegate = appDelegate
        super.init()
    }

    func start() {
        guard shortcutTask == nil else { return }
        let releases = KeyboardShortcuts.events(.keyUp, for: .toggleTVRemote)
        shortcutTask = Task { [weak self] in
            for await _ in releases {
                self?.toggleRemote()
            }
        }
    }

    func stop() {
        shortcutTask?.cancel()
        shortcutTask = nil
        dismissShortcutPanel()
        if let settingsWindow {
            if let sheet = settingsWindow.attachedSheet {
                settingsWindow.endSheet(sheet)
            }
            settingsWindow.close()
        }
    }

    func toggleRemote() {
        toggleRemote(openMenuBarPopover: Self.openNativePopover)
    }

    func toggleRemote(openMenuBarPopover: (NSScreen?) -> Bool) {
        guard appDelegate != nil, NSApp.modalWindow == nil, settingsWindow == nil else { return }
        if let window = activeRemoteWindow, window === popoverWindow {
            popoverHost?.dismissPopover?()
            dismissShortcutPanel()
        } else if shortcutWindow != nil {
            dismissShortcutPanel()
        } else if !openMenuBarPopover(currentScreen) {
            showShortcutPanel()
        }
    }

    private static func openNativePopover(on screen: NSScreen?) -> Bool {
        // The native button can still open its popover when the menu bar is offscreen.
        guard let button = menuBarButton(on: screen) ?? menuBarButton(on: nil) else { return false }
        button.performClick(nil)
        return true
    }

    private var currentScreen: NSScreen? {
        let pointer = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
    }

    private static func menuBarButton(on screen: NSScreen?) -> NSStatusBarButton? {
        // Older SwiftUI versions expose the status button in one of the app's windows.
        for window in NSApp.windows {
            if let screen, !window.isVisible || screen.frame.intersection(window.frame).isEmpty { continue }
            if let view = window.contentView, let button = statusButton(in: view),
               button.isEnabled, button.target != nil, button.action != nil {
                return button
            }
        }
        return nil
    }

    private static func statusButton(in view: NSView) -> NSStatusBarButton? {
        if let button = view as? NSStatusBarButton { return button }
        return view.subviews.lazy.compactMap(statusButton(in:)).first
    }

    fileprivate func registerPopoverHost(_ host: TVRemotePopoverWindowReader.WindowProbe) {
        popoverHost = host
    }

    func menuBarPopoverBecameKey(_ window: NSWindow) {
        guard window === popoverWindow else { return }
        lastPopoverFrame = window.frame
        dismissShortcutPanel()
    }

    private func showShortcutPanel() {
        guard let appDelegate else { return }
        let content = TVRemoteHostingView(rootView: TVRemotePanel(
            appDelegate: appDelegate,
            isShortcutPanel: true
        ))
        let window = TVRemoteWindow(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: currentScreen
        )
        window.title = String(localized: "TV Remote")
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .ignoresCycle]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = content
        window.initialFirstResponder = content
        shortcutWindow = window
        content.onSizeChange = { [weak self, weak window] in
            guard let self, let window, window === self.shortcutWindow else { return }
            self.updateShortcutPanelPlacement()
        }
        updateShortcutPanelPlacement()
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }

    func updateShortcutPanelPlacement() {
        guard let window = shortcutWindow, let content = window.contentView as? TVRemoteHostingView else { return }
        let size = content.intrinsicContentSize
        guard size.width > 0, size.height > 0 else { return }

        let reference = window.isVisible ? window.frame : lastPopoverFrame
        let screen = window.isVisible ? window.screen ?? currentScreen : currentScreen
        guard let bounds = screen?.visibleFrame, let reference,
              !bounds.intersection(reference).isEmpty else {
            if size != window.frame.size { window.setContentSize(size) }
            window.center()
            return
        }

        let x = max(bounds.minX, min(reference.minX, bounds.maxX - size.width))
        let y = min(bounds.maxY - size.height, max(bounds.minY, reference.maxY - size.height))
        let frame = NSRect(origin: NSPoint(x: x, y: y), size: size)
        if window.frame != frame { window.setFrame(frame, display: window.isVisible) }
    }

    private func dismissShortcutPanel() {
        guard let window = shortcutWindow else { return }
        window.close()
        shortcutWindow = nil
        window.contentView = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let window = notification.object as? TVRemoteWindow else { return }
        DispatchQueue.main.async { [weak self, weak window] in
            guard let self, let window, window === self.shortcutWindow, !window.isKeyWindow else { return }
            self.dismissShortcutPanel()
        }
    }

    func configureShortcut() {
        guard NSApp.modalWindow == nil else { return }
        // Request activation while AppKit is still handling the menu selection.
        NSApp.activate()

        // Let the menu finish tracking before showing the shortcut recorder.
        DispatchQueue.main.async { [weak self] in
            guard let self, NSApp.modalWindow == nil else { return }
            if self.popoverWindow?.isVisible == true {
                self.popoverHost?.dismissPopover?()
            }
            self.dismissShortcutPanel()
            let window = self.settingsWindow ?? TVRemoteShortcutSettingsPanel()
            if self.settingsWindow == nil {
                window.delegate = self
                self.settingsWindow = window
                window.center()
            }
            let frontWindow = window.attachedSheet ?? window
            frontWindow.makeKeyAndOrderFront(nil)
            if !frontWindow.isKeyWindow {
                frontWindow.orderFrontRegardless()
            }
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let settingsWindow, sender === settingsWindow else { return true }
        return settingsWindow.validateBeforeClosing()
    }

    func windowWillClose(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window === settingsWindow {
            settingsWindow = nil
        }
    }
}

struct TVRemotePopoverWindowReader: NSViewRepresentable {
    @Environment(\.dismiss) private var dismiss
    let controller: TVRemoteShortcutController

    func makeNSView(context: Context) -> WindowProbe {
        let view = WindowProbe(frame: .zero)
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: WindowProbe, context: Context) {
        view.controller = controller
        view.dismissPopover = dismiss.callAsFunction
    }

    final class WindowProbe: NSView {
        weak var controller: TVRemoteShortcutController?
        var dismissPopover: (() -> Void)?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil { controller?.registerPopoverHost(self) }
        }
    }
}

private final class TVRemoteWindow: NSPanel {
    override var canBecomeKey: Bool { true }
}

private final class TVRemoteHostingView: NSHostingView<TVRemotePanel> {
    var onSizeChange: (() -> Void)?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in self?.onSizeChange?() }
    }
}

extension KeyboardShortcuts.Name {
    static let toggleTVRemote = Self("toggleTVRemote", initial: .init(.r, modifiers: [.control, .shift, .command]))
}
