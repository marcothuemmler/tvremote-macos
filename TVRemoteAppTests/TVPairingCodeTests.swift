import Testing
@testable import TVRemoteApp

@MainActor
struct TVPairingCodeTests {
    @Test(arguments: [
        ("", ""),
        ("07", "07"),
        ("0001", "0001"),
        ("0 1-2\n34", "0123"),
        ("１١2٣3", "23"),
        ("apple tv", "")
    ])
    func normalizesTypedAndPastedPINs(_ input: (String, String)) {
        #expect(TVPairingCode.normalize(input.0) == input.1)
    }
}
