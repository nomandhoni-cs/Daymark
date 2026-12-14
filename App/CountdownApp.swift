import SwiftUI
import WidgetKit

@main
struct DaymarkApp: App {
    @StateObject private var store = CountdownStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 760, minHeight: 540)
                .tint(Brand.indigo)
                .preferredColorScheme(store.preferences.appearance.colorScheme)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Countdown…") {
                    NotificationCenter.default.post(name: .countdownNewItem, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }

        // Menu bar (taskbar) countdown: user-controllable in Settings.
        MenuBarExtra(isInserted: Binding(
            get: { store.preferences.showInMenuBar },
            set: { newValue in store.updatePreferences { prefs in prefs.showInMenuBar = newValue } }
        )) {
            MenuBarContent()
                .environmentObject(store)
        } label: {
            MenuBarLabel()
                .environmentObject(store)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(store)
        }
    }
}

extension DisplayPreferences.Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Notification.Name {
    static let countdownNewItem = Notification.Name("countdownNewItem")
}

private struct MenuBarLabel: View {
    @EnvironmentObject private var store: CountdownStore

    var body: some View {
        if let item = store.featured {
            switch store.preferences.menuBarStyle {
            case .iconOnly:
                Image(systemName: item.iconName)
            case .daysOnly:
                Text("\(item.remaining(at: .now).day ?? 0)d")
            case .titleAndDays:
                Label(daysLabel(for: item), systemImage: item.iconName)
            }
        } else {
            Image(systemName: "hourglass")
        }
    }

    private func daysLabel(for item: CountdownItem) -> String {
        let remaining = item.remaining(at: .now)
        if item.isPast() { return item.titleOrFallback }
        if let days = remaining.day, days > 0 { return "\(item.titleOrFallback) • \(days)d" }
        if let hours = remaining.hour, hours > 0 { return "\(item.titleOrFallback) • \(hours)h" }
        return item.titleOrFallback
    }
}

private struct MenuBarContent: View {
    @EnvironmentObject private var store: CountdownStore
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let item = store.featured {
                VStack(alignment: .leading, spacing: 6) {
                    Label(item.titleOrFallback, systemImage: item.iconName)
                        .font(.headline)
                    Text(item.formattedTargetDate)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !item.isPast() {
                        // System SF Pro timer: ticks every second, no reloads.
                        Text(timerInterval: Date.now...item.targetDate, countsDown: true, showsHours: true)
                            .font(.title3.monospacedDigit().weight(.semibold))
                            .foregroundStyle(item.accent.color)
                    } else {
                        Text("Happened")
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Label("No countdowns yet", systemImage: "hourglass")
                        .font(.headline)
                    Text("Create one in the app and it will appear here and in the desktop widget.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            Button("Open Daymark") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut("o", modifiers: .command)
            Button("Reload Widgets") { store.reloadWidgets() }
            Button("Settings…") { openSettings() }
            Divider()
            Button("Quit Daymark") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .padding(14)
        .frame(width: 300)
    }
}

private struct SettingsView: View {
    @EnvironmentObject private var store: CountdownStore
    @State private var confirmingClearAll = false

    var body: some View {
        Form {
            Section("Where your countdown appears") {
                Toggle("Show in menu bar", isOn: binding(\.showInMenuBar))
                if store.preferences.showInMenuBar {
                    Picker("Menu bar shows", selection: binding(\.menuBarStyle)) {
                        ForEach(DisplayPreferences.MenuBarStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                }
                Toggle("Show past countdowns in list", isOn: binding(\.showPastCountdowns))
                Text("Desktop widgets are added from Notification Center (click the date/time in the menu bar → Edit Widgets…). Each widget can show a different countdown: right-click it → Edit Widget.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Reload Widgets") { store.reloadWidgets() }
            }

            Section("Appearance") {
                Picker("Appearance", selection: binding(\.appearance)) {
                    ForEach(DisplayPreferences.Appearance.allCases) { appearance in
                        Text(appearance.rawValue).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
                Text("Daymark uses the system font (SF Pro) and follows macOS Light/Dark and Liquid Glass materials automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Sync") {
                LabeledContent("Shared App Group") {
                    Text(store.isUsingAppGroup ? "On: app & widget stay in sync" : "Off: sign the app with a team in Xcode to sync edits to widgets")
                        .foregroundStyle(store.isUsingAppGroup ? .green : .orange)
                        .font(.caption)
                }
            }

            Section("Your data") {
                Button("Load sample: exam routine (9 exams)") { store.loadSampleExamRoutine() }
                Text("Optional starting point: the Honours 4th Year Accounting routine, first exam 10 Jan 2027 at 1:00 PM. Nothing is loaded unless you ask for it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Delete all countdowns…", role: .destructive) { confirmingClearAll = true }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .padding()
        .confirmationDialog("Delete all countdowns?", isPresented: $confirmingClearAll) {
            Button("Delete Everything", role: .destructive) { store.clearAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every countdown from the app and widget. This can't be undone.")
        }
    }

    private func binding<T>(_ keyPath: WritableKeyPath<DisplayPreferences, T>) -> Binding<T> {
        Binding(
            get: { store.preferences[keyPath: keyPath] },
            set: { newValue in store.updatePreferences { prefs in prefs[keyPath: keyPath] = newValue } }
        )
    }
}
