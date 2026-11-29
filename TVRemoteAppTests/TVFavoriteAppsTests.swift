import Foundation
import Testing
@testable import TVRemoteApp

@MainActor
struct TVFavoriteAppsTests {
    @Test func migratesLegacyFavoritesToOneDevice() throws {
        var store = TVFavoriteApps(savedLists: Data(), legacyFavorites: "video,,music")
        #expect(store.needsMigration)
        #expect(store.ids(for: "living-room") == ["video", "music"])

        store.setIDs(store.legacyIDs, for: "living-room")
        let reloaded = try TVFavoriteApps(savedLists: store.encoded(), legacyFavorites: "video,,music")

        #expect(reloaded.ids(for: "living-room") == ["video", "music"])
        #expect(reloaded.ids(for: "bedroom").isEmpty)
        #expect(!reloaded.needsMigration)
    }

    @Test func keepsAnExplicitlyEmptyFavoritesListAfterReloading() throws {
        var store = TVFavoriteApps(savedLists: Data(), legacyFavorites: "video")
        store.setIDs(["music"], for: "bedroom")
        store.setIDs([], for: "living-room")
        let reloaded = try TVFavoriteApps(savedLists: store.encoded(), legacyFavorites: "video")

        #expect(reloaded.ids(for: "living-room").isEmpty)
        #expect(reloaded.ids(for: "bedroom") == ["music"])
        #expect(!reloaded.needsMigration)
    }

    @Test func recoversLegacyFavoritesFromMalformedSavedData() {
        let store = TVFavoriteApps(savedLists: Data("{".utf8), legacyFavorites: "video")
        #expect(store.needsMigration)
        #expect(store.ids(for: "living-room") == ["video"])
    }

    @Test func reordersInstalledAppsAndKeepsTheUninstalledAppsInPlace() {
        let store = TVFavoriteApps(savedLists: Data(), legacyFavorites: "video,uninstalled,music,photo")
        let visible = ["video", "music", "photo"]

        #expect(store.moving("video", onto: "photo", visibleIDs: visible, for: "living-room")
                == ["music", "uninstalled", "photo", "video"])
        #expect(store.moving("photo", onto: "video", visibleIDs: visible, for: "living-room")
                == ["photo", "uninstalled", "video", "music"])
    }

    @Test func ignoresDropsOnTheSameAppOrAnUnavailableApp() {
        let store = TVFavoriteApps(savedLists: Data(), legacyFavorites: "video,music,uninstalled")
        let visible = ["video", "music"]

        #expect(store.moving("video", onto: "video", visibleIDs: visible, for: "living-room") == nil)
        #expect(store.moving("video", onto: "uninstalled", visibleIDs: visible, for: "living-room") == nil)
        #expect(store.moving("uninstalled", onto: "video", visibleIDs: visible, for: "living-room") == nil)
    }
}
