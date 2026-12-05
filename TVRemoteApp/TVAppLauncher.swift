import AppKit
import SwiftUI
import ItsytvCore

struct TVAppLauncher: View {
    let remote: AppleTVManager

    @AppStorage("favoriteAppleTVApps") private var legacyFavorites = ""
    @AppStorage("favoriteAppleTVAppsByDevice") private var savedFavoriteLists = Data()
    @State private var showsApps = false
    @State private var query = ""
    @State private var shelfDrag: ShelfDrag?
    @State private var shelfOriginX: CGFloat = 0
    @State private var shelfWidth: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @GestureState private var isDraggingTile = false
    @State private var appArtwork: [String: NSImage] = [:]
    @State private var requestedArtwork: Set<String> = []
    @FocusState private var searchFocused: Bool
    @FocusState private var focusedFavoriteID: String?

    private let tileWidth: CGFloat = 56
    private let tileSpacing: CGFloat = 8
    private let shelfHeight: CGFloat = 54

    private struct ShelfDrag {
        let appID: String
        let location: CGPoint
        let targetIndex: Int
    }

    private struct TVApp: Identifiable {
        let id: String
        let name: String
    }

    private var apps: [TVApp] {
        remote.installedApps.map { TVApp(id: $0.bundleID, name: $0.name) }
    }

    private var favoriteStore: TVFavoriteApps {
        TVFavoriteApps(savedLists: savedFavoriteLists, legacyFavorites: legacyFavorites)
    }

    private var favoriteIDs: [String] {
        guard let deviceID = remote.connectedDeviceID else { return [] }
        return favoriteStore.ids(for: deviceID)
    }

    private var favorites: [TVApp] {
        favorites(for: favoriteIDs)
    }

    private func favorites(for ids: [String]) -> [TVApp] {
        guard !ids.isEmpty else { return [] }
        let namesByID = Dictionary(remote.installedApps, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { id in
            namesByID[id].map { TVApp(id: id, name: $0) }
        }
    }

    private func previewOrder(_ favorites: [TVApp]) -> [TVApp] {
        var order = favorites
        guard let drag = shelfDrag,
              let source = order.firstIndex(where: { $0.id == drag.appID }),
              order.indices.contains(drag.targetIndex), source != drag.targetIndex else { return order }
        let app = order.remove(at: source)
        order.insert(app, at: drag.targetIndex)
        return order
    }

    private var searchTerm: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matchingApps(in apps: [TVApp]) -> [TVApp] {
        let term = searchTerm
        return term.isEmpty ? apps : apps.filter { $0.name.localizedStandardContains(term) }
    }

    var body: some View {
        let ids = favoriteIDs
        let favorites = self.favorites(for: ids)

        return VStack(alignment: .leading, spacing: 0) {
            Divider()
                .padding(.bottom, 8)
            compactShelf(favorites: favorites)

            AppDrawerHeight(progress: showsApps ? 1 : 0) {
                appDrawer(pinnedIDs: Set(ids))
                    .padding(.top, 8)
                    .disabled(!showsApps)
            }
            .clipped()
            .contentShape(Rectangle())
            .allowsHitTesting(showsApps)
            .accessibilityHidden(!showsApps)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: showsApps)
        }
        .onAppear {
            let store = favoriteStore
            if store.needsMigration { saveFavoriteIDs(store.legacyIDs) }
            remote.fetchApps()
        }
    }

    private func compactShelf(favorites: [TVApp]) -> some View {
        HStack(spacing: 8) {
            if favorites.isEmpty {
                emptyFavorites
            } else {
                ScrollViewReader { scroll in
                    ScrollView(.horizontal) {
                        // Keep the source tile mounted while its neighbors move.
                        HStack(spacing: tileSpacing) {
                            ForEach(previewOrder(favorites)) { app in
                                favoriteTile(app, firstFavoriteID: favorites.first?.id).id(app.id)
                            }
                        }
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: shelfDrag?.targetIndex)
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.frame(in: .named("favoriteAppsShelf")).minX
                        } action: { origin in
                            shelfOriginX = origin
                            if let drag = shelfDrag {
                                updateDrag(appID: drag.appID, at: drag.location)
                            }
                        }
                    }
                    .coordinateSpace(name: "favoriteAppsShelf")
                    .scrollIndicators(.hidden)
                    .mask { favoritesEdgeMask(count: favorites.count) }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                        shelfWidth = width
                    }
                    .onChange(of: favorites.first?.id) { _, firstID in
                        if let firstID { scroll.scrollTo(firstID, anchor: .leading) }
                    }
                    .task(id: shelfDrag?.appID) {
                        guard let appID = shelfDrag?.appID else { return }
                        while !Task.isCancelled {
                            do { try await Task.sleep(for: .milliseconds(180)) }
                            catch { return }
                            guard let drag = shelfDrag, drag.appID == appID else { return }
                            if let step = edgeScrollStep(at: drag.location) {
                                scroll.scrollTo(step.appID, anchor: step.anchor)
                            }
                        }
                    }
                }
                .frame(height: shelfHeight)
                .overlay(alignment: .topLeading) { draggedIcon(favorites: favorites) }
                .accessibilityLabel("Favorite apps")
            }

            Button {
                if showsApps {
                    closeApps()
                } else {
                    openApps()
                }
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: showsApps ? "chevron.up" : "square.grid.2x2")
                        .font(.system(size: 15, weight: .medium))
                        .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                        .frame(width: 22, height: 20)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: showsApps)
                        .accessibilityHidden(true)
                    Text("Apps")
                        .font(.caption)
                }
                .frame(width: 58, height: 54)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Browse Apple TV apps")
            .accessibilityValue(Text(showsApps ? "Expanded" : "Collapsed"))
        }
        .onChange(of: isDraggingTile) { _, tracking in
            if !tracking { endShelfDrag() }
        }
    }

    private var emptyFavorites: some View {
        Group {
            if showsApps {
                Text("Pin apps to keep them here.")
                    .frame(maxWidth: .infinity, minHeight: shelfHeight, alignment: .leading)
            } else {
                Button(action: openApps) {
                    Label("Add favorites", systemImage: "pin")
                        .frame(maxWidth: .infinity, minHeight: shelfHeight, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the app list where you can pin favorites")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func favoritesFadeWidth(count: Int) -> CGFloat {
        guard shelfWidth > 0, count > 0 else { return 0 }

        let contentWidth = CGFloat(count) * tileWidth + CGFloat(count - 1) * tileSpacing
        let overflow = layoutDirection == .rightToLeft
            ? -shelfOriginX
            : shelfOriginX + contentWidth - shelfWidth

        return min(22, min(shelfWidth, max(0, overflow)))
    }

    private func favoritesEdgeMask(count: Int) -> some View {
        let fadeWidth = favoritesFadeWidth(count: count)
        return HStack(spacing: 0) {
            Rectangle().fill(Color.black)

            if fadeWidth > 0 {
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fadeWidth)
            }
        }
    }

    private func appDrawer(pinnedIDs: Set<String>) -> some View {
        let closeOnEscape: (() -> Void)? = showsApps ? { closeApps() } : nil
        let apps = self.apps
        let matches = matchingApps(in: apps)

        return VStack(alignment: .leading, spacing: 8) {
            TextField("Search installed apps", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onSubmit {
                    if !searchTerm.isEmpty, let app = matchingApps(in: self.apps).first { open(app) }
                }

            if apps.isEmpty {
                Button("Refresh App List") { remote.fetchApps() }
            } else if matches.isEmpty {
                Text("No matching apps")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matches) { app in appRow(app, pinned: pinnedIDs.contains(app.id)) }
                    }
                }
                .frame(height: CGFloat(min(matches.count, 6)) * 32)
            }
        }
        .padding(8)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(HierarchicalShapeStyle.quaternary)
        }
        .onExitCommand(perform: closeOnEscape)
    }

    @ViewBuilder
    private func draggedIcon(favorites: [TVApp]) -> some View {
        if let drag = shelfDrag, shelfWidth > 0,
           favorites.contains(where: { $0.id == drag.appID }) {
            PinnedTVAppIcon(bundleID: drag.appID, artwork: appArtwork[drag.appID])
                .scaleEffect(1.08)
                .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
                .position(
                    x: min(max(drag.location.x, 22), max(22, shelfWidth - 22)),
                    y: min(max(drag.location.y - 6, 17), 36)
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func favoriteTile(_ app: TVApp, firstFavoriteID: String?) -> some View {
        ZStack {
            Color.clear
            VStack(spacing: 4) {
                PinnedTVAppIcon(bundleID: app.id, artwork: appArtwork[app.id])
                Text(app.name)
                    .font(.caption)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
            .opacity(shelfDrag?.appID == app.id ? 0 : 1)
        }
        .frame(width: tileWidth, height: shelfHeight)
        .contentShape(Rectangle())
        .gesture(favoriteGesture(app))
        .focusable(interactions: .activate)
        .focused($focusedFavoriteID, equals: app.id)
        .onKeyPress(keys: [.return, .space], phases: .down) { _ in
            open(app)
            return .handled
        }
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(app) }
        .contextMenu {
            if let firstFavoriteID, firstFavoriteID != app.id {
                Button("Move to Front") { _ = moveFavorite(app.id, onto: firstFavoriteID) }
            }
            Button("Unpin \(app.name)") { togglePin(app) }
        }
        .onAppear { fetchArtwork(for: app) }
    }

    private func favoriteGesture(_ app: TVApp) -> some Gesture {
        DragGesture(minimumDistance: 7, coordinateSpace: .named("favoriteAppsShelf"))
            .updating($isDraggingTile) { _, tracking, _ in tracking = true }
            .onChanged { value in
                updateDrag(appID: app.id, at: value.location)
            }
            .onEnded { value in
                let original = favorites
                if let index = dropIndex(at: value.location, count: original.count), original.indices.contains(index) {
                    _ = moveFavorite(app.id, onto: original[index].id)
                }
                endShelfDrag()
            }
            .exclusively(before: TapGesture().onEnded { open(app) })
    }

    private func endShelfDrag() {
        shelfDrag = nil
        focusedFavoriteID = nil
    }

    private func updateDrag(appID: String, at location: CGPoint) {
        let favorites = self.favorites
        guard let source = favorites.firstIndex(where: { $0.id == appID }) else { return }
        let index = dropIndex(at: location, count: favorites.count) ?? shelfDrag?.targetIndex ?? source
        shelfDrag = ShelfDrag(appID: appID, location: location, targetIndex: index)
    }

    private func dropIndex(at location: CGPoint, count: Int) -> Int? {
        guard count > 0, shelfWidth > 0, location.x >= 0, location.x <= shelfWidth,
              location.y >= -8, location.y <= shelfHeight + 8 else { return nil }

        let pitch = tileWidth + tileSpacing
        let relativeX = location.x - shelfOriginX
        let physicalIndex = Int(((relativeX - tileWidth / 2) / pitch).rounded())
        let bounded = min(max(physicalIndex, 0), count - 1)
        return layoutDirection == .rightToLeft ? count - 1 - bounded : bounded
    }

    private func edgeScrollStep(at location: CGPoint) -> (appID: String, anchor: UnitPoint)? {
        guard location.x >= 0, location.x <= shelfWidth,
              location.y >= 0, location.y <= shelfHeight else { return nil }

        let pitch = tileWidth + tileSpacing
        let order = previewOrder(favorites)
        let physical = layoutDirection == .rightToLeft ? Array(order.reversed()) : order
        let visible = physical.indices.filter { index in
            let left = shelfOriginX + CGFloat(index) * pitch
            return left + tileWidth > 0 && left < shelfWidth
        }

        if location.x < 22, let first = visible.first {
            let left = shelfOriginX + CGFloat(first) * pitch
            if left < -1 { return (physical[first].id, .leading) }
            if first > 0 { return (physical[first - 1].id, .leading) }
        }
        if location.x > shelfWidth - 22, let last = visible.last {
            let right = shelfOriginX + CGFloat(last) * pitch + tileWidth
            if right > shelfWidth + 1 { return (physical[last].id, .trailing) }
            if last + 1 < physical.count { return (physical[last + 1].id, .trailing) }
        }
        return nil
    }

    private func appRow(_ app: TVApp, pinned: Bool) -> some View {
        HStack(spacing: 6) {
            Button {
                open(app)
            } label: {
                Text(app.name)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                togglePin(app)
            } label: {
                Label(pinned ? "Unpin" : "Pin", systemImage: pinned ? "pin.fill" : "pin")
                    .font(.caption)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: 58, alignment: .trailing)
                    .frame(height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(pinned ? "Unpin \(app.name)" : "Pin \(app.name)")
        }
    }

    private func fetchArtwork(for app: TVApp) {
        guard !requestedArtwork.contains(app.id) else { return }
        requestedArtwork.insert(app.id)
        AppIconFetcher.fetchIconData(bundleID: app.id, name: app.name) { data in
            if let data, let image = NSImage(data: data) {
                appArtwork[app.id] = image
            }
        }
    }

    private func open(_ app: TVApp) {
        remote.launchApp(bundleID: app.id)
        closeApps()
    }

    private func openApps() {
        query = ""
        showsApps = true
    }

    private func closeApps() {
        searchFocused = false
        showsApps = false
    }

    private func saveFavoriteIDs(_ ids: [String]) {
        guard let deviceID = remote.connectedDeviceID else { return }

        var store = favoriteStore
        store.setIDs(ids, for: deviceID)
        if let encoded = try? store.encoded() {
            savedFavoriteLists = encoded
        }
    }

    private func togglePin(_ app: TVApp) {
        var ids = favoriteIDs
        if ids.contains(app.id) {
            ids.removeAll { $0 == app.id }
        } else {
            ids.append(app.id)
        }
        saveFavoriteIDs(ids)
    }

    private func moveFavorite(_ sourceID: String, onto targetID: String) -> Bool {
        guard let deviceID = remote.connectedDeviceID,
              let reordered = favoriteStore.moving(
                  sourceID, onto: targetID, visibleIDs: favorites.map(\.id), for: deviceID
              ) else { return false }

        saveFavoriteIDs(reordered)
        return true
    }
}

private struct AppDrawerHeight: Layout {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        guard progress > 0, let drawer = subviews.first else { return .zero }
        let expanded = drawer.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: expanded.width, height: expanded.height * min(progress, 1))
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        guard progress > 0 else { return }
        // Keep the drawer's contents at their natural size and clip from the bottom.
        subviews.first?.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}

private struct PinnedTVAppIcon: View {
    let bundleID: String
    let artwork: NSImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7).fill(.quaternary)
            if let artwork {
                Image(nsImage: artwork).resizable().scaledToFit()
            } else {
                Image(systemName: AppIconFetcher.builtInSymbols[bundleID] ?? "app")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 50, height: 34)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .accessibilityHidden(true)
    }
}
