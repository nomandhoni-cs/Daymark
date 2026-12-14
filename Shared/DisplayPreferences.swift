import Foundation

/// Where and how countdowns appear: the user's placement controls.
/// Stored in the shared App Group container so the app, menu bar and
/// widget all honour the same choices.
struct DisplayPreferences: Codable, Equatable, Sendable {
    /// Show the countdown in the menu bar (taskbar) at all.
    var showInMenuBar: Bool = true
    /// What the menu bar label shows.
    var menuBarStyle: MenuBarStyle = .titleAndDays
    /// Default seconds behaviour for new countdowns / unconfigured widgets.
    var showLiveSeconds: Bool = true
    /// App appearance.
    var appearance: Appearance = .system
    /// Keep finished countdowns visible in the list.
    var showPastCountdowns: Bool = true

    init(
        showInMenuBar: Bool = true,
        menuBarStyle: MenuBarStyle = .titleAndDays,
        showLiveSeconds: Bool = true,
        appearance: Appearance = .system,
        showPastCountdowns: Bool = true
    ) {
        self.showInMenuBar = showInMenuBar
        self.menuBarStyle = menuBarStyle
        self.showLiveSeconds = showLiveSeconds
        self.appearance = appearance
        self.showPastCountdowns = showPastCountdowns
    }

    // Tolerant decoding: a removed menu-bar style (e.g. old "Live timer")
    // falls back to the default instead of discarding every preference.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        showInMenuBar = try c.decodeIfPresent(Bool.self, forKey: .showInMenuBar) ?? true
        let rawStyle = try c.decodeIfPresent(String.self, forKey: .menuBarStyle) ?? ""
        menuBarStyle = MenuBarStyle(rawValue: rawStyle) ?? .titleAndDays
        showLiveSeconds = try c.decodeIfPresent(Bool.self, forKey: .showLiveSeconds) ?? true
        let rawAppearance = try c.decodeIfPresent(String.self, forKey: .appearance) ?? ""
        appearance = Appearance(rawValue: rawAppearance) ?? .system
        showPastCountdowns = try c.decodeIfPresent(Bool.self, forKey: .showPastCountdowns) ?? true
    }

    enum MenuBarStyle: String, Codable, CaseIterable, Identifiable, Sendable {
        case titleAndDays = "Title & days left"
        case daysOnly = "Days left only"
        case iconOnly = "Icon only"

        var id: String { rawValue }
    }

    enum Appearance: String, Codable, CaseIterable, Identifiable, Sendable {
        case system = "System"
        case light = "Light"
        case dark = "Dark"

        var id: String { rawValue }
    }
}

enum PreferencesStorage {
    static let key = "displayPreferences.v1"

    static func load() -> DisplayPreferences {
        guard let data = CountdownStorage.defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(DisplayPreferences.self, from: data)
        else { return DisplayPreferences() }
        return decoded
    }

    static func save(_ preferences: DisplayPreferences) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        CountdownStorage.defaults.set(data, forKey: key)
    }
}
