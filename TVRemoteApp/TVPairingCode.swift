enum TVPairingCode {
    static let length = 4

    static func normalize(_ input: String) -> String {
        String(input.filter { "0123456789".contains($0) }.prefix(length))
    }
}
