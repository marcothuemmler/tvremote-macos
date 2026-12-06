import AppKit
import KeyboardShortcuts

final class TVRemoteShortcutSettingsPanel: NSPanel {
    private let name = KeyboardShortcuts.Name.toggleTVRemote
    private let shortcutDescription = NSTextField(wrappingLabelWithString: "")
    private let restoreButton = NSButton(title: String(localized: "Restore Default"), target: nil, action: nil)
    private var previous: KeyboardShortcuts.Shortcut?

    init() {
        previous = KeyboardShortcuts.getShortcut(for: name)
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 0),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )

        title = String(localized: "Global Keyboard Shortcut")
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior.insert(.moveToActiveSpace)

        let recorder = KeyboardShortcuts.RecorderCocoa(for: name) { [weak self] _ in
            self?.updateShortcutControls()
        }
        recorder.setAccessibilityLabel(title)
        recorder.validateShortcut = { shortcut in
            if shortcut.modifiers == .command, shortcut.nsMenuItemKeyEquivalent?.lowercased() == "k" {
                return .disallow(reason: String(localized: "⌘K opens the Apple TV keyboard. Choose a different shortcut."))
            }
            return .allow
        }

        restoreButton.target = self
        restoreButton.action = #selector(restoreDefault)
        let done = NSButton(title: String(localized: "Close"), target: self, action: #selector(performClose(_:)))
        done.keyEquivalent = "\r"

        let buttons = NSStackView(views: [restoreButton, done])
        buttons.spacing = 8
        let content = NSStackView(views: [shortcutDescription, recorder, buttons])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 16
        content.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        shortcutDescription.preferredMaxLayoutWidth = 300
        content.widthAnchor.constraint(greaterThanOrEqualToConstant: 340).isActive = true
        contentView = content
        updateShortcutControls()
        setContentSize(content.fittingSize)
        initialFirstResponder = done
    }

    override func cancelOperation(_ sender: Any?) {
        performClose(sender)
    }

    func validateBeforeClosing() -> Bool {
        guard attachedSheet == nil else { return false }
        makeFirstResponder(nil)
        if let shortcut = KeyboardShortcuts.getShortcut(for: name),
           shortcut != previous, !KeyboardShortcuts.isEnabled(for: name) {
            KeyboardShortcuts.setShortcut(previous, for: name)
            updateShortcutControls()
            showConflict(String(localized: "This keyboard shortcut is unavailable."))
            return false
        }
        return true
    }

    @objc private func restoreDefault() {
        let conflictTitle = String(localized: "The default shortcut is unavailable.")
        guard let standard = name.initialShortcut, !standard.isTakenBySystem else {
            showConflict(conflictTitle)
            return
        }

        defer { updateShortcutControls() }
        makeFirstResponder(nil)
        let current = KeyboardShortcuts.getShortcut(for: name)
        KeyboardShortcuts.setShortcut(standard, for: name)
        if KeyboardShortcuts.isEnabled(for: name) {
            previous = standard
            return
        }

        if current != standard {
            KeyboardShortcuts.setShortcut(current, for: name)
        }
        showConflict(conflictTitle)
    }

    private func updateShortcutControls() {
        let shortcut = KeyboardShortcuts.getShortcut(for: name)
        let isEnabled = KeyboardShortcuts.isEnabled(for: name)
        shortcutDescription.stringValue = if shortcut != nil, !isEnabled {
            String(localized: "This keyboard shortcut is unavailable.")
        } else {
            String(localized: "Show or hide the remote from any app.")
        }
        restoreButton.isEnabled = shortcut != name.initialShortcut || !isEnabled
    }

    private func showConflict(_ title: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = String(localized: "Choose a different shortcut.")
        alert.addButton(withTitle: String(localized: "Close"))
        alert.beginSheetModal(for: self, completionHandler: nil)
    }
}
