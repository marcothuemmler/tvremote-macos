import Foundation

struct TVFavoriteApps {
    let legacyIDs: [String]
    private var lists: [String: [String]]

    init(savedLists: Data, legacyFavorites: String) {
        self.lists = (try? JSONDecoder().decode([String: [String]].self, from: savedLists)) ?? [:]
        self.legacyIDs = legacyFavorites.split(separator: ",").map(String.init)
    }

    var needsMigration: Bool {
        lists.isEmpty && !legacyIDs.isEmpty
    }

    func ids(for deviceID: String) -> [String] {
        lists[deviceID] ?? (lists.isEmpty ? legacyIDs : [])
    }

    mutating func setIDs(_ ids: [String], for deviceID: String) {
        lists[deviceID] = ids
    }

    func encoded() throws -> Data {
        try JSONEncoder().encode(lists)
    }

    func moving(_ sourceID: String, onto targetID: String, visibleIDs: [String], for deviceID: String) -> [String]? {
        var visibleOrder = visibleIDs
        guard sourceID != targetID,
              let source = visibleOrder.firstIndex(of: sourceID),
              let target = visibleOrder.firstIndex(of: targetID) else { return nil }

        visibleOrder.remove(at: source)
        visibleOrder.insert(sourceID, at: target)

        // Preserve the slots of favorites that aren't installed on this Apple TV.
        let visible = Set(visibleOrder)
        var replacements = visibleOrder.makeIterator()
        return ids(for: deviceID).map { id in
            visible.contains(id) ? (replacements.next() ?? id) : id
        }
    }
}
