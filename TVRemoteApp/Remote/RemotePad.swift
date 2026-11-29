import AppKit
import SwiftUI

struct RemotePad: NSViewRepresentable {
    let sensitivity: CGFloat
    let showsClickHighlight: Bool
    let invertsHorizontalSwipes: Bool
    let invertsVerticalSwipes: Bool
    let onSelect: () -> Void
    let onTouchBegan: () -> Void
    let onTouchMoved: (CGPoint) -> Void
    let onTouchEnded: (CGPoint, CGPoint) -> Void

    func makeNSView(context: Context) -> PadView {
        PadView(frame: .zero)
    }

    func updateNSView(_ view: PadView, context: Context) {
        view.sensitivity = sensitivity
        view.showsClickHighlight = showsClickHighlight
        view.invertsHorizontalSwipes = invertsHorizontalSwipes
        view.invertsVerticalSwipes = invertsVerticalSwipes
        view.onSelect = onSelect
        view.onTouchBegan = onTouchBegan
        view.onTouchMoved = onTouchMoved
        view.onTouchEnded = onTouchEnded
    }

    final class PadView: NSView {
        var showsClickHighlight = true {
            didSet {
                if oldValue != showsClickHighlight { needsDisplay = true }
            }
        }

        var invertsHorizontalSwipes = false
        var invertsVerticalSwipes = false
        var onSelect: (() -> Void)?
        var onTouchBegan: (() -> Void)?
        var onTouchMoved: ((CGPoint) -> Void)?
        var onTouchEnded: ((CGPoint, CGPoint) -> Void)?

        var sensitivity = SwipeSensitivity.standard.multiplier
        private var isTracking = false
        private var translation = CGPoint.zero
        private var velocity = CGPoint.zero
        private var lastMovementTime: TimeInterval?

        private var clickStartedOnPad = false
        private var clearHighlight: Task<Void, Never>?
        private var isHighlighted = false {
            didSet {
                if oldValue != isHighlighted { needsDisplay = true }
            }
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
            true
        }

        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            guard showsClickHighlight, isHighlighted else { return }

            NSColor.labelColor.withAlphaComponent(0.085).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 14, yRadius: 14).fill()
        }

        override func mouseDown(with event: NSEvent) {
            clearHighlight?.cancel()
            clickStartedOnPad = containsPointer(event)
            isHighlighted = clickStartedOnPad
        }

        override func mouseDragged(with event: NSEvent) {
            isHighlighted = clickStartedOnPad && containsPointer(event)
        }

        override func mouseUp(with event: NSEvent) {
            let shouldSelect = clickStartedOnPad && containsPointer(event)
            clickStartedOnPad = false
            isHighlighted = shouldSelect
            guard shouldSelect else { return }

            // A light tap can release before AppKit draws the pressed state.
            clearHighlight = Task { [weak self] in
                do {
                    try await Task.sleep(for: .milliseconds(95))
                } catch {
                    return
                }
                self?.isHighlighted = false
            }
            onSelect?()
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil {
                clearHighlight?.cancel()
                clickStartedOnPad = false
                isHighlighted = false
                endTouch(with: .zero)
            }
            super.viewWillMove(toWindow: newWindow)
        }

        private func containsPointer(_ event: NSEvent) -> Bool {
            bounds.contains(convert(event.locationInWindow, from: nil))
        }

        override func scrollWheel(with event: NSEvent) {
            guard event.momentumPhase.isEmpty else { return }

            switch event.phase {
            case .began, .changed:
                guard event.hasPreciseScrollingDeltas else { return }
                if event.phase == .began { endTouch(with: .zero) }
                if !isTracking { beginTouch() }
                moveTouch(with: event)
            case .ended:
                let movedRecently = lastMovementTime.map { event.timestamp - $0 < 0.08 } ?? false
                endTouch(with: movedRecently ? velocity : .zero)
            case .cancelled:
                endTouch(with: .zero)
            default:
                break
            }
        }

        private func beginTouch() {
            isTracking = true
            translation = .zero
            velocity = .zero
            lastMovementTime = nil
            onTouchBegan?()
        }

        private func moveTouch(with event: NSEvent) {
            let deviceDirection: CGFloat = event.isDirectionInvertedFromDevice ? 1 : -1
            let horizontalDirection: CGFloat = invertsHorizontalSwipes ? -1 : 1
            let verticalDirection: CGFloat = invertsVerticalSwipes ? -1 : 1
            let dx = event.scrollingDeltaX * deviceDirection * horizontalDirection * sensitivity
            let dy = event.scrollingDeltaY * deviceDirection * verticalDirection * sensitivity
            guard dx != 0 || dy != 0 else { return }

            translation.x += dx
            translation.y += dy
            if let previousTime = lastMovementTime, event.timestamp > previousTime {
                let interval = max(event.timestamp - previousTime, 0.008)
                velocity = CGPoint(x: dx / interval, y: dy / interval)
            }
            lastMovementTime = event.timestamp
            onTouchMoved?(translation)
        }

        private func endTouch(with releaseVelocity: CGPoint) {
            guard isTracking else { return }
            isTracking = false
            onTouchEnded?(translation, releaseVelocity)
        }
    }
}
