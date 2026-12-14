import Foundation
import SwiftUI

/// Shared persistence for the app and the widget extension.
///
/// Data lives in the App Group container so the widget reads exactly what
/// the app wrote. If the App Group is unavailable (e.g. unsigned local
/// build), we fall back to standard defaults: and both targets ship the
/// same built-in seed data, so the widget still shows something useful.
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
        guard let data = defaults.data(forKey: itemsKey),
              let decoded = try? JSONDecoder().decode([CountdownItem].self, from: data)
        else { return [] }
        return decoded
    }

    static func saveItems(_ items: [CountdownItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: itemsKey)
    }

    static func loadPinnedID() -> UUID? {
        guard let raw = defaults.string(forKey: pinnedIDKey) else { return nil }
        return UUID(uuidString: raw)
    }

    static func savePinnedID(_ id: UUID?) {
        if let id {
            defaults.set(id.uuidString, forKey: pinnedIDKey)
        } else {
            defaults.removeObject(forKey: pinnedIDKey)
        }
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
