import AppKit
import SwiftUI
import ItsytvCore

/// The touch surface remains the default; a mouse can use discrete HID commands instead.
enum RemoteNavigationMode: String, CaseIterable {
    case touchpad, directional

    var label: LocalizedStringResource {
        switch self {
        case .touchpad: "Touchpad"
        case .directional: "Directional Pad"
        }
    }
}

/// A continuous clickpad ring with four independent, wedge-shaped hit regions.
private struct RemoteRingSector: Shape {
    let angle: Double

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.55
        let start = Angle.degrees(angle - 45)
        let end = Angle.degrees(angle + 45)
        var path = Path()
        path.addArc(center: center, radius: outer, startAngle: start, endAngle: end, clockwise: false)
        path.addLine(to: CGPoint(x: center.x + inner * CGFloat(cos(end.radians)),
                                 y: center.y + inner * CGFloat(sin(end.radians))))
        path.addArc(center: center, radius: inner, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}

private struct RemoteRingButtonStyle<S: Shape>: ButtonStyle {
    let shape: S

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                shape.fill(Color.primary.opacity(configuration.isPressed ? 0.16 : 0))
            }
            .contentShape(shape)
    }
}

struct RemoteDirectionalPad: View {
    let remote: AppleTVManager
    let height: CGFloat
    let onInteraction: () -> Void

    var body: some View {
        let size = max(1, min(height - 16, 200))
        let centerSize = size * 0.55

        ZStack {
            Circle()
                .fill(Color.primary.opacity(0.08))
                .overlay { Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1) }
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            direction(.up, "chevron.up", "Up", angle: -90, size: size)
            direction(.right, "chevron.right", "Right", angle: 0, size: size)
            direction(.down, "chevron.down", "Down", angle: 90, size: size)
            direction(.left, "chevron.left", "Left", angle: 180, size: size)

            Button {
                onInteraction()
                remote.pressButton(.select)
            } label: {
                Circle()
                    .fill(Color.primary.opacity(0.06))
                    .overlay { Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 1) }
                    .frame(width: centerSize, height: centerSize)
                    .contentShape(Circle())
            }
            .buttonStyle(RemoteRingButtonStyle(shape: Circle()))
            .focusEffectDisabled()
            .accessibilityLabel("Select")
            .help("Select")
        }
        .frame(width: size, height: size)
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private func direction(_ button: CompanionButton, _ symbol: String, _ title: LocalizedStringResource,
                           angle: Double, size: CGFloat) -> some View {
        let sector = RemoteRingSector(angle: angle)
        let radius = size * 0.39
        let radians = angle * .pi / 180

        return Button {
            onInteraction()
            remote.pressButton(button)
        } label: {
            sector.fill(Color.clear)
                .overlay {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .medium))
                        .offset(x: radius * CGFloat(cos(radians)), y: radius * CGFloat(sin(radians)))
                        .allowsHitTesting(false)
                }
                .frame(width: size, height: size)
                .contentShape(sector)
        }
        .buttonStyle(RemoteRingButtonStyle(shape: sector))
        .focusEffectDisabled()
        .accessibilityLabel(title)
        .help(title)
    }
}

/// Maps only unmodified keys while the remote navigation area has keyboard focus.
enum RemoteKeyboardMapping {
    static let keys: Set<KeyEquivalent> = [
        .upArrow, .downArrow, .leftArrow, .rightArrow, .return, .escape, .space, .home
    ]

    static func button(for key: KeyEquivalent) -> CompanionButton? {
        switch key {
        case .upArrow: .up
        case .downArrow: .down
        case .leftArrow: .left
        case .rightArrow: .right
        case .return: .select
        case .escape: .menu
        case .space: .playPause
        case .home: .home
        default: nil
        }
    }

    static func supportsHold(_ button: CompanionButton) -> Bool {
        switch button {
        case .up, .down, .left, .right, .select, .menu, .home: true
        default: false
        }
    }
}

/// ItsytvCore tracks a single held button. Never overlap keyboard holds or
/// send an old button-up to a replacement Apple TV.
@MainActor
final class RemoteKeyboardInput {
    enum Command: Equatable {
        case down(CompanionButton), up(CompanionButton), click(CompanionButton)
    }

    private var held: (button: CompanionButton, deviceID: String)?
    private var consumed = Set<KeyEquivalent>()
    private var volumeKeys: [UInt16: (deviceID: String, lastStep: TimeInterval)] = [:]

    func handle(
        _ press: KeyPress,
        remote: AppleTVManager,
        onPlaybackToggle: () -> Void
    ) -> KeyPress.Result {
        let deviceID = remote.connectionStatus == .connected ? remote.connectedDeviceID : nil
        let commands = handle(key: press.key, phase: press.phase,
                              modifiers: press.modifiers, deviceID: deviceID)
        guard let commands else { return .ignored }
        send(commands, to: remote)
        if commands.contains(.click(.playPause)) { onPlaybackToggle() }
        return .handled
    }

    /// nil means the key is unhandled; an empty array consumes it without a command.
    func handle(key: KeyEquivalent, phase: KeyPress.Phases,
                modifiers: EventModifiers = [], deviceID: String?) -> [Command]? {
        guard let button = RemoteKeyboardMapping.button(for: key) else { return nil }
        if phase == .up {
            guard consumed.remove(key) != nil else { return nil }
            return held?.button == button ? release(deviceID: deviceID) : []
        }
        guard modifiers.intersection([.command, .control, .option, .shift]).isEmpty,
              let deviceID else { return nil }
        // Ignore system-generated key repeats: tvOS handles real held buttons.
        guard phase == .down else { return consumed.contains(key) ? [] : nil }
        guard consumed.insert(key).inserted else { return [] }
        var commands = release(deviceID: deviceID)
        if RemoteKeyboardMapping.supportsHold(button) {
            held = (button, deviceID)
            commands.append(.down(button))
        } else {
            commands.append(.click(button))
        }
        return commands
    }

    func releaseAll(remote: AppleTVManager) {
        let deviceID = remote.connectionStatus == .connected ? remote.connectedDeviceID : nil
        send(releaseAll(deviceID: deviceID), to: remote)
    }

    func handleVolumeKey(_ event: NSEvent, remote: AppleTVManager) -> Bool {
        let deviceID = remote.connectionStatus == .connected ? remote.connectedDeviceID : nil
        let phase: KeyPress.Phases
        if event.type == .keyUp {
            phase = .up
        } else {
            phase = event.isARepeat ? .repeat : .down
        }
        guard let commands = handleVolumeKey(
            keyCode: event.keyCode, characters: event.characters, phase: phase,
            modifiers: event.modifierFlags, deviceID: deviceID, timestamp: event.timestamp
        ) else { return false }
        send(commands, to: remote)
        return true
    }

    func handleVolumeKey(
        keyCode: UInt16, characters: String?, phase: KeyPress.Phases,
        modifiers: NSEvent.ModifierFlags = [], deviceID: String?, timestamp: TimeInterval
    ) -> [Command]? {
        if phase == .up {
            return volumeKeys.removeValue(forKey: keyCode) != nil ? [] : nil
        }
        guard modifiers.intersection([.command, .control, .option]).isEmpty,
              let deviceID else { return nil }

        let button: CompanionButton
        switch characters {
        case "-", "−": button = .volumeDown
        case "+": button = .volumeUp
        default: return nil
        }

        if phase == .repeat {
            guard let activeKey = volumeKeys[keyCode], activeKey.deviceID == deviceID else { return nil }
            // Companion releases each click after 50 ms. Leave time for that release.
            guard timestamp - activeKey.lastStep >= 0.075 else { return [] }
        }
        volumeKeys[keyCode] = (deviceID, timestamp)
        return [.click(button)]
    }

    func releaseAll(deviceID: String?) -> [Command] {
        consumed.removeAll()
        volumeKeys.removeAll()
        return release(deviceID: deviceID)
    }

    private func release(deviceID: String?) -> [Command] {
        guard let held else { return [] }
        self.held = nil
        return held.deviceID == deviceID ? [.up(held.button)] : []
    }

    private func send(_ commands: [Command], to remote: AppleTVManager) {
        for command in commands {
            switch command {
            case .down(let button): remote.pressDown(button)
            case .up(let button):
                if remote.heldButton == button { remote.release(button) }
            case .click(let button): remote.pressButton(button)
            }
        }
    }
}
