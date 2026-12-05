import AppKit
import SwiftUI

struct TVDevicePicker<MenuContent: View>: View {
    let title: Text
    let height: CGFloat
    @ViewBuilder let menuContent: () -> MenuContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var anchor = NSView()
    @State private var isMenuOpen = false

    var body: some View {
        Button(action: showMenu) {
            HStack(spacing: 7) {
                Image(systemName: "appletv.fill")
                    .font(.system(size: 16, weight: .medium))
                    .symbolRenderingMode(.monochrome)
                    .frame(width: 22)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                title
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isMenuOpen ? openChevronAngle : 0))
                    .frame(width: 14, height: 14)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isMenuOpen)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .modifier(RemoteKeySurface(isProminent: true))
            .background {
                MenuAnchor(view: anchor)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Apple TV")
        .accessibilityValue(title)
    }

    private var openChevronAngle: Double {
        layoutDirection == .leftToRight ? 90 : -90
    }

    private func showMenu() {
        guard anchor.window != nil, !isMenuOpen else { return }

        // The standalone AppKit menu does not inherit the SwiftUI locale.
        let menu = NSHostingMenu(rootView: menuContent().environment(\.locale, .current))
        isMenuOpen = true
        defer { isMenuOpen = false }
        // AppKit tracks the menu until an item is selected or the menu is dismissed.
        menu.popUp(positioning: nil, at: anchor.bounds.origin, in: anchor)
    }

    private struct MenuAnchor: NSViewRepresentable {
        let view: NSView

        func makeNSView(context: Context) -> NSView { view }

        func updateNSView(_ nsView: NSView, context: Context) {}
    }
}
