import SwiftUI
import ItsytvCore

struct RemoteKeyFace: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let symbol: String
    let height: CGFloat
    var symbolSize: CGFloat = 16
    var symbolWeight: Font.Weight = .medium

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: symbolSize, weight: symbolWeight))
            .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: symbol)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}

struct RemoteKeySurface<Outline: InsettableShape>: ViewModifier {
    let isPressed: Bool
    let isProminent: Bool
    let shape: Outline

    init(isPressed: Bool = false, isProminent: Bool = false, shape: Outline = Capsule()) {
        self.isPressed = isPressed
        self.isProminent = isProminent
        self.shape = shape
    }

    func body(content: Content) -> some View {
        let idleOpacity = isProminent ? 0.13 : 0.08

        content
            .background(
                Color.primary.opacity(isPressed ? 0.20 : idleOpacity),
                in: shape
            )
            .overlay {
                shape
                    .strokeBorder(Color.primary.opacity(isProminent ? 0.17 : 0.10), lineWidth: 1)
                    // Capsule strokes can leave straight marks outside the fill.
                    .clipShape(shape)
                    .allowsHitTesting(false)
            }
            .contentShape(shape)
    }
}

struct RemoteKeyButtonStyle<Outline: InsettableShape>: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let shape: Outline

    init(shape: Outline = Capsule()) {
        self.shape = shape
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(RemoteKeySurface(isPressed: configuration.isPressed, shape: shape))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

struct TVPowerControl: View {
    let remote: AppleTVManager
    let size: CGFloat

    private var canSleep: Bool { remote.connectionStatus == .connected }
    private var canUsePower: Bool { canSleep || remote.lastConnectedDeviceID != nil }
    private var powerHelp: LocalizedStringResource {
        canSleep ? "Open Control Center on Apple TV. Hold to sleep." : "Wake Apple TV"
    }

    var body: some View {
        RemoteKeyFace(symbol: "power", height: size)
            .frame(width: size)
            .modifier(RemoteKeySurface())
            .gesture(
                LongPressGesture(minimumDuration: 0.8)
                    .exclusively(before: TapGesture())
                    .onEnded { gesture in
                        switch gesture {
                        case .first:
                            if canSleep { sleep() }
                        case .second:
                            pressPower()
                        }
                    }
            )
            .focusable(interactions: .activate)
            .onKeyPress(keys: [.return, .space], phases: .down) { press in
                if press.modifiers.contains(.shift) {
                    guard canSleep else { return .ignored }
                    sleep()
                } else {
                    pressPower()
                }
                return .handled
            }
            .accessibilityLabel("Power")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(Text(powerHelp))
            .accessibilityAction { pressPower() }
            .accessibilityActions {
                if canSleep {
                    Button("Sleep Apple TV", action: sleep)
                }
            }
            .help(powerHelp)
            .disabled(!canUsePower)
            .opacity(canUsePower ? 1 : 0.4)
    }

    private func pressPower() {
        guard canUsePower else { return }
        if canSleep {
            remote.pressButton(.home, action: .hold)
        } else {
            remote.pressButton(.wake)
        }
    }

    private func sleep() {
        guard canSleep else { return }
        remote.pressButton(.sleep)
    }
}

struct BackControl: View {
    @Environment(\.isEnabled) private var isEnabled

    let remote: AppleTVManager

    var body: some View {
        let diameter: CGFloat = 68

        RemoteKeyFace(symbol: "chevron.backward", height: diameter, symbolSize: 24, symbolWeight: .regular)
            .frame(width: diameter)
            .modifier(RemoteKeySurface(isProminent: true, shape: Circle()))
            .gesture(
                LongPressGesture(minimumDuration: 0.45)
                    .exclusively(before: TapGesture())
                    .onEnded { gesture in
                        switch gesture {
                        case .first:
                            remote.pressButton(.menu, action: .hold)
                        case .second:
                            remote.pressButton(.menu)
                        }
                    }
            )
            .accessibilityLabel("Back")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { remote.pressButton(.menu) }
            .accessibilityAction(named: Text("Go to Home Screen")) {
                remote.pressButton(.menu, action: .hold)
            }
            .help("Back · Hold for Home Screen")
            .opacity(isEnabled ? 1 : 0.4)
    }
}
