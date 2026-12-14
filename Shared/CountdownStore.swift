import Foundation
import SwiftUI

/// Shared persistence for the app and the widget extension.
///
/// Primary store is the App Group container (signed builds). Direct DMG
/// builds are signed without a provisioning profile, so they cannot use
/// an App Group: those run unsandboxed and mirror every save to a plain
/// JSON file in Application Support, which both processes can read.
/// Writes always go to both places; reads prefer the App Group, then
/// legacy locations from earlier builds, then the mirror file.
enum CountdownStorage {
    static let appGroupID = "group.com.nomandhoni.daymark"
    static let itemsKey = "countdownItems.v1"
    static let pinnedIDKey = "pinnedCountdownID.v1"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var appGroupAvailable: Bool {
        UserDefaults(suiteName: appGroupID) != nil
    }

    static func loadItems() -> [CountdownItem] {
        // Clean first run: nothing is saved until the user creates (or
        // explicitly loads) a countdown. No sample data is forced on anyone.
        if let data = defaults.data(forKey: itemsKey),
           let decoded = try? JSONDecoder().decode([CountdownItem].self, from: data) {
            // Materialise the mirror file once, so unsandboxed builds and
            // later widget processes have a durable shared copy even if
            // the suite backing file is the only thing that existed.
            if loadMirror() == nil {
                writeMirror(items: decoded, pinnedID: defaults.string(forKey: pinnedIDKey))
            }
            return decoded
        }
        // One-time migration: builds signed before App Group support stored
        // items in the app's own defaults (standard, or an isolated suite
        // file inside the app container). Carry them over so the widget
        // (which can only read the shared container) sees them too.
        if appGroupAvailable {
            if let legacy = UserDefaults.standard.data(forKey: itemsKey),
               let decoded = try? JSONDecoder().decode([CountdownItem].self, from: legacy) {
                defaults.set(legacy, forKey: itemsKey)
                writeMirror(items: decoded, pinnedID: defaults.string(forKey: pinnedIDKey))
                return decoded
            }
            if let legacySuite = legacySuiteDefaults(),
               let legacy = legacySuite[itemsKey] as? Data,
               let decoded = try? JSONDecoder().decode([CountdownItem].self, from: legacy) {
                defaults.set(legacy, forKey: itemsKey)
                if let pinned = legacySuite[pinnedIDKey] as? String {
                    defaults.set(pinned, forKey: pinnedIDKey)
                }
                writeMirror(items: decoded, pinnedID: legacySuite[pinnedIDKey] as? String)
                return decoded
            }
        }
        // Unsandboxed DMG builds: the mirror file is the shared store.
        if let mirror = loadMirror() {
            return mirror.items
        }
        // Legacy isolated suite file inside the old app container
        // (reachable when running unsandboxed under the real home dir).
        if let legacySuite = legacySuiteDefaults(),
           let legacy = legacySuite[itemsKey] as? Data,
           let decoded = try? JSONDecoder().decode([CountdownItem].self, from: legacy) {
            writeMirror(items: decoded, pinnedID: legacySuite[pinnedIDKey] as? String)
            return decoded
        }
        return []
    }

    /// The suite file created inside the app container by unsigned builds.
    /// Checks the current library location first, then the legacy app
    /// container under the real home directory (unsandboxed runs).
    private static func legacySuiteDefaults() -> [String: Any]? {
        var candidatePaths: [String] = []
        if let library = NSSearchPathForDirectoriesInDomains(.libraryDirectory, .userDomainMask, true).first {
            candidatePaths.append("\(library)/Preferences/\(appGroupID).plist")
        }
        let bundleID = Bundle.main.bundleIdentifier ?? "com.nomandhoni.daymark"
        candidatePaths.append("\(NSHomeDirectory())/Library/Containers/\(bundleID)/Data/Library/Preferences/\(appGroupID).plist")
        for path in candidatePaths {
            if let dict = NSDictionary(contentsOfFile: path) as? [String: Any], !dict.isEmpty {
                return dict
            }
        }
        return nil
    }

    // MARK: - Mirror file (shared Application Support store)

    private struct MirrorState: Codable {
        var items: [CountdownItem]
        var pinnedID: String?
    }

    private static var mirrorURL: URL? {
        guard let support = NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true).first else { return nil }
        return URL(fileURLWithPath: support)
            .appendingPathComponent("Daymark", isDirectory: true)
            .appendingPathComponent("countdowns.json")
    }

    private static func loadMirror() -> MirrorState? {
        guard let url = mirrorURL,
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(MirrorState.self, from: data)
    }

    private static func writeMirror(items: [CountdownItem], pinnedID: String?) {
        guard let url = mirrorURL,
              let data = try? JSONEncoder().encode(MirrorState(items: items, pinnedID: pinnedID)) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    static func saveItems(_ items: [CountdownItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: itemsKey)
        writeMirror(items: items, pinnedID: loadPinnedID()?.uuidString)
    }

    static func loadPinnedID() -> UUID? {
        if let raw = defaults.string(forKey: pinnedIDKey), let id = UUID(uuidString: raw) {
            return id
        }
        if let raw = loadMirror()?.pinnedID, let id = UUID(uuidString: raw) {
            return id
        }
        if let legacy = legacySuiteDefaults(),
           let raw = legacy[pinnedIDKey] as? String {
            return UUID(uuidString: raw)
        }
        return nil
    }

    static func savePinnedID(_ id: UUID?) {
        if let id {
            defaults.set(id.uuidString, forKey: pinnedIDKey)
        } else {
            defaults.removeObject(forKey: pinnedIDKey)
        }
        writeMirror(items: loadItemsWithoutMirror(), pinnedID: id?.uuidString)
    }

    /// Current items without recursing into the mirror (used when writing it).
    private static func loadItemsWithoutMirror() -> [CountdownItem] {
        if let data = defaults.data(forKey: itemsKey),
           let decoded = try? JSONDecoder().decode([CountdownItem].self, from: data) {
            return decoded
        }
        return loadMirror()?.items ?? []
    }

    /// The countdown the widget/menu bar should feature: the pinned one
    /// while it is still in the future, otherwise the next upcoming one.
    static func featuredItem(from items: [CountdownItem], at date: Date = .now) -> CountdownItem? {
        let sorted = items.sorted { $0.targetDate < $1.targetDate }
        if let pinnedID = loadPinnedID(),
           let pinned = sorted.first(where: { $0.id == pinnedID }),
           pinned.targetDate > date {
            return pinned
        }
        return sorted.first { $0.targetDate > date } ?? sorted.last
    }

    static func upcomingItems(from items: [CountdownItem], at date: Date = .now, limit: Int) -> [CountdownItem] {
        Array(items.filter { $0.targetDate > date }.sorted { $0.targetDate < $1.targetDate }.prefix(limit))
    }
}

/// Observable store used by the app. Every mutation persists to the
/// shared container and reloads widget timelines.
@MainActor
final class CountdownStore: ObservableObject {
    @Published private(set) var items: [CountdownItem] {
        didSet { persist() }
    }
    @Published var selectedID: UUID?
    @Published var preferences: DisplayPreferences {
        didSet {
            PreferencesStorage.save(preferences)
            reloadWidgets()
        }
    }

    init() {
        preferences = PreferencesStorage.load()
        let loaded = CountdownStorage.loadItems()
        items = loaded.sorted { $0.targetDate < $1.targetDate }
        selectedID = CountdownStorage.featuredItem(from: items)?.id ?? items.first?.id
    }

    func updatePreferences(_ mutate: (inout DisplayPreferences) -> Void) {
        var copy = preferences
        mutate(&copy)
        if copy != preferences { preferences = copy }
    }

    var featured: CountdownItem? { CountdownStorage.featuredItem(from: items) }

    var isUsingAppGroup: Bool { CountdownStorage.appGroupAvailable }

    func item(withID id: UUID?) -> CountdownItem? {
        guard let id else { return nil }
        return items.first { $0.id == id }
    }

    func add(_ item: CountdownItem) {
        items.append(item)
        items.sort { $0.targetDate < $1.targetDate }
        selectedID = item.id
    }

    func update(_ item: CountdownItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
        items.sort { $0.targetDate < $1.targetDate }
    }

    func delete(_ item: CountdownItem) {
        items.removeAll { $0.id == item.id }
        if selectedID == item.id { selectedID = featured?.id }
        if CountdownStorage.loadPinnedID() == item.id { CountdownStorage.savePinnedID(nil) }
    }

    func duplicate(_ item: CountdownItem) {
        var copy = item
        copy.id = UUID()
        copy.title = item.title + " Copy"
        add(copy)
    }

    /// Pin a countdown as the one featured by the widget and menu bar.
    func pin(_ item: CountdownItem) {
        CountdownStorage.savePinnedID(item.id)
        selectedID = item.id
        reloadWidgets()
        objectWillChange.send()
    }

    func unpin() {
        CountdownStorage.savePinnedID(nil)
        reloadWidgets()
        objectWillChange.send()
    }

    var pinnedID: UUID? { CountdownStorage.loadPinnedID() }

    func isPinned(_ item: CountdownItem) -> Bool { pinnedID == item.id }

    /// Opt-in sample data: the Honours 4th Year exam routine.
    /// Offered from onboarding/Settings: never loaded automatically.
    func loadSampleExamRoutine() {
        items = CountdownItem.seedExamRoutine
        CountdownStorage.savePinnedID(CountdownItem.seedExamRoutine.first?.id)
        selectedID = featured?.id
    }

    func restoreExamRoutine() { loadSampleExamRoutine() }

    /// Remove everything and return to a clean first-run state.
    func clearAll() {
        CountdownStorage.savePinnedID(nil)
        items = []
        selectedID = nil
    }

    func reloadWidgets() {
        #if canImport(WidgetKit)
        // Reload happens in the app target which links WidgetKit.
        WidgetCenterReload.reload()
        #endif
    }

    private func persist() {
        CountdownStorage.saveItems(items)
        reloadWidgets()
    }
}

#if canImport(WidgetKit)
import WidgetKit

enum WidgetCenterReload {
    static func reload() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
#endif

extension CountdownItem {
    /// Honours 4th Year: Accounting Department routine (from the supplied
    /// image). Every exam starts at 1:00 PM; first exam 10 Jan 2027.
    static var seedExamRoutine: [CountdownItem] {
        // Fixed IDs so re-seeding is stable.
        func id(_ n: Int) -> UUID {
            UUID(uuidString: String(format: "24250100-0000-4000-8000-%012d", n))!
        }
        func exam(_ n: Int, _ day: Int, _ month: Int, _ subject: String, _ code: String) -> CountdownItem {
            var components = DateComponents()
            components.year = month == 2 ? 2027 : 2027
            components.month = month
            components.day = day
            components.hour = 13
            components.minute = 0
            let date = Calendar.current.date(from: components) ?? .now
            return CountdownItem(
                id: id(n),
                title: subject,
                subtitle: "Paper \(code) • 1:00 PM",
                note: "Verify the latest notice before each examination.",
                iconName: "graduationcap.fill",
                accent: .indigo,
                targetDate: date
            )
        }
        return [
            exam(1, 10, 1, "Accounting Theory", "242501"),
            exam(2, 13, 1, "Advanced Auditing & Professional Ethics", "242503"),
            exam(3, 17, 1, "Accounting Information Systems", "242505"),
            exam(4, 20, 1, "Organizational Behavior", "242507"),
            exam(5, 25, 1, "Corporate Law and Practices", "242509"),
            exam(6, 28, 1, "Working Capital Management & Financial Statement Analysis", "242511"),
            exam(7, 1, 2, "Advanced Accounting - II", "242513"),
            exam(8, 4, 2, "Investment Analysis & Portfolio Management", "242515"),
            exam(9, 7, 2, "Research Methodology", "242517"),
        ]
        .sorted { $0.targetDate < $1.targetDate }
    }
}
