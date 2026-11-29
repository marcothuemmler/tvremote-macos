import SwiftUI
import Testing
@testable import TVRemoteApp

@MainActor
struct RemoteKeyboardInputTests {
    @Test func directionalHoldIgnoresAutoRepeat() {
        let input = RemoteKeyboardInput()
        #expect(input.handle(key: .upArrow, phase: .down, deviceID: "A") == [.down(.up)])
        #expect(input.handle(key: .upArrow, phase: .repeat, deviceID: "A") == [])
        #expect(input.handle(key: .upArrow, phase: .up, deviceID: "A") == [.up(.up)])
    }

    @Test func secondDirectionReleasesFirst() {
        let input = RemoteKeyboardInput()
        #expect(input.handle(key: .leftArrow, phase: .down, deviceID: "A") == [.down(.left)])
        #expect(input.handle(key: .rightArrow, phase: .down, deviceID: "A") == [.up(.left), .down(.right)])
        #expect(input.handle(key: .leftArrow, phase: .up, deviceID: "A") == [])
        #expect(input.handle(key: .rightArrow, phase: .up, deviceID: "A") == [.up(.right)])
    }

    @Test func focusLossReleasesHeldButtonOnce() {
        let input = RemoteKeyboardInput()
        _ = input.handle(key: .return, phase: .down, deviceID: "A")
        #expect(input.releaseAll(deviceID: "A") == [.up(.select)])
        #expect(input.releaseAll(deviceID: "A") == [])
        #expect(input.handle(key: .return, phase: .up, deviceID: "A") == nil)
    }

    @Test func neverReleasesToReplacementDevice() {
        let input = RemoteKeyboardInput()
        _ = input.handle(key: .downArrow, phase: .down, deviceID: "A")
        #expect(input.releaseAll(deviceID: "B") == [])
        #expect(input.handle(key: .downArrow, phase: .up, deviceID: "B") == nil)
    }

    @Test func ignoresModifiedAndDisconnectedKeys() {
        let input = RemoteKeyboardInput()
        #expect(input.handle(key: .upArrow, phase: .down, modifiers: .command, deviceID: "A") == nil)
        #expect(input.handle(key: .upArrow, phase: .down, deviceID: nil) == nil)
    }

    @Test func playbackDoesNotRepeat() {
        let input = RemoteKeyboardInput()
        #expect(input.handle(key: .space, phase: .down, deviceID: "A") == [.click(.playPause)])
        #expect(input.handle(key: .space, phase: .repeat, deviceID: "A") == [])
        #expect(input.handle(key: .space, phase: .up, deviceID: "A") == [])
    }
}
