import SwiftUI
import ItsytvCore

struct TVVolumeFooter: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredButton: CompanionButton?

    let remote: AppleTVManager

    var body: some View {
        HStack(spacing: 8) {
            Text("Volume")
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Spacer()

            volumeButton(.volumeDown, symbol: "speaker.minus", title: "Volume Down", keyHint: "−")
            volumeButton(.volumeUp, symbol: "speaker.plus", title: "Volume Up", keyHint: "+")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(
            Color.primary.opacity(colorScheme == .dark ? 0.045 : 0.022),
            in: UnevenRoundedRectangle(bottomLeadingRadius: 16, bottomTrailingRadius: 16)
        )
        .buttonRepeatBehavior(.enabled)
    }

    private func volumeButton(
        _ button: CompanionButton, symbol: String, title: LocalizedStringResource, keyHint: String
    ) -> some View {
        Button {
            guard remote.connectionStatus == .connected else { return }
            remote.pressButton(button)
        } label: {
            RemoteKeyFace(symbol: symbol, height: 28, symbolSize: 14)
                .frame(width: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(VolumeButtonStyle(isHovered: hoveredButton == button))
        .onHover { isHovered in
            if isHovered {
                hoveredButton = button
            } else if hoveredButton == button {
                hoveredButton = nil
            }
        }
        .accessibilityLabel(title)
        .help(Text(verbatim: "\(String(localized: title)) (\(keyHint))"))
    }

    private struct VolumeButtonStyle: ButtonStyle {
        let isHovered: Bool

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .background {
                    if configuration.isPressed || isHovered {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(configuration.isPressed ? 0.16 : 0.08))
                    }
                }
        }
    }
}
