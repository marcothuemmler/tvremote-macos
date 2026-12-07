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

    @Test func volumeShortcutsUseTheTypedSymbol() {
        let input = RemoteKeyboardInput()
        #expect(input.handleVolumeKey(keyCode: 27, characters: "-", phase: .down,
                                      deviceID: "A", timestamp: 1) == [.click(.volumeDown)])
        #expect(input.handleVolumeKey(keyCode: 24, characters: "+", phase: .down, modifiers: .shift,
                                      deviceID: "A", timestamp: 2) == [.click(.volumeUp)])
        #expect(input.handleVolumeKey(keyCode: 69, characters: "+", phase: .down, modifiers: .numericPad,
                                      deviceID: "A", timestamp: 3) == [.click(.volumeUp)])
        #expect(input.handleVolumeKey(keyCode: 24, characters: "=", phase: .down,
                                      deviceID: "A", timestamp: 4) == nil)
    }

    @Test func volumeShortcutsLeaveModifiedAndDisconnectedKeysUnhandled() {
        let input = RemoteKeyboardInput()
        #expect(input.handleVolumeKey(keyCode: 24, characters: "+", phase: .down, modifiers: [.shift, .command],
                                      deviceID: "A", timestamp: 1) == nil)
        #expect(input.handleVolumeKey(keyCode: 27, characters: "-", phase: .down,
                                      deviceID: nil, timestamp: 2) == nil)
    }

    @Test func volumeRepeatWaitsForClickReleaseAndTracksThePhysicalKey() {
        let input = RemoteKeyboardInput()
        _ = input.handleVolumeKey(keyCode: 24, characters: "+", phase: .down, modifiers: .shift,
                                  deviceID: "A", timestamp: 1)
        #expect(input.handleVolumeKey(keyCode: 24, characters: "+", phase: .repeat, modifiers: .shift,
                                      deviceID: "A", timestamp: 1.03) == [])
        #expect(input.handleVolumeKey(keyCode: 24, characters: "+", phase: .repeat, modifiers: .shift,
                                      deviceID: "A", timestamp: 1.1) == [.click(.volumeUp)])
        #expect(input.handleVolumeKey(keyCode: 24, characters: "=", phase: .up,
                                      deviceID: "A", timestamp: 1.2) == [])
        #expect(input.handleVolumeKey(keyCode: 24, characters: "+", phase: .repeat, modifiers: .shift,
                                      deviceID: "A", timestamp: 1.3) == nil)
    }

    @Test func volumeRepeatStopsAfterDeviceChangeOrFocusLoss() {
        let input = RemoteKeyboardInput()
        _ = input.handleVolumeKey(keyCode: 27, characters: "-", phase: .down, deviceID: "A", timestamp: 1)
        #expect(input.handleVolumeKey(keyCode: 27, characters: "-", phase: .repeat,
                                      deviceID: "B", timestamp: 2) == nil)
        #expect(input.releaseAll(deviceID: "A") == [])
        #expect(input.handleVolumeKey(keyCode: 27, characters: "-", phase: .repeat,
                                      deviceID: "A", timestamp: 3) == nil)
    }
}
