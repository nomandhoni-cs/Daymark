import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: CountdownStore
    @State private var showingEditor = false
    @State private var editingItem: CountdownItem?
    @State private var showingWidgetHelp = false
    @State private var searchText = ""

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editingItem = nil
                    showingEditor = true
                } label: {
                    Label("New Countdown", systemImage: "plus.circle.fill")
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            ToolbarItem(placement: .automatic) {
                Button {
                    showingWidgetHelp = true
                } label: {
                    Label("Add Widget to Desktop", systemImage: "widget.small")
                }
            }
        }
        .sheet(isPresented: $showingEditor) {
            CountdownEditorView(item: editingItem ?? .template, isNew: editingItem == nil) { result in
                if editingItem == nil {
                    store.add(result)
                } else {
                    store.update(result)
                }
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showingWidgetHelp) {
            WidgetHelpView()
                .environmentObject(store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .countdownNewItem)) { _ in
            editingItem = nil
            showingEditor = true
        }
    }

    // MARK: - Sidebar

    private var filteredItems: [CountdownItem] {
        var sorted = store.items.sorted { $0.targetDate < $1.targetDate }
        if !store.preferences.showPastCountdowns {
            sorted = sorted.filter { !$0.isPast() }
        }
        guard !searchText.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(searchText)
                || $0.subtitle.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var sidebar: some View {
        List(selection: $store.selectedID) {
            Section("Featured") {
                if let featured = store.featured {
                    row(for: featured)
                        .contextMenu { rowContextMenu(for: featured) }
                } else {
                    Text("No countdowns")
                        .foregroundStyle(.secondary)
                }
            }
            Section("All Countdowns") {
                ForEach(filteredItems) { item in
                    row(for: item)
                        .tag(item.id)
                        .contextMenu { rowContextMenu(for: item) }
                }
                .onDelete { offsets in
                    for index in offsets {
                        store.delete(filteredItems[index])
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Countdowns")
        .searchable(text: $searchText, prompt: "Search countdowns")
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Divider()
                Text("\(store.items.count) countdown\(store.items.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !store.isUsingAppGroup {
                    Label("App Group off: see Settings for widget sync", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
    }

    private func row(for item: CountdownItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.iconName)
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(item.accent.color, in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.titleOrFallback)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if store.isPinned(item) {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(item.accent.color)
                            .help("Featured in widget & menu bar")
                    }
                }
                Text(item.isPast() ? "Happened • \(item.formattedTargetDate)" : item.formattedTargetDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if !item.isPast() {
                Text(daysText(for: item))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(item.accent.color)
            }
        }
        .padding(.vertical, 2)
    }

    private func daysText(for item: CountdownItem) -> String {
        let c = item.remaining(at: .now)
        if let days = c.day, days > 0 { return "\(days)d" }
        if let hours = c.hour, hours > 0 { return "\(hours)h" }
        if let minutes = c.minute, minutes > 0 { return "\(minutes)m" }
        return "\(c.second ?? 0)s"
    }

    @ViewBuilder
    private func rowContextMenu(for item: CountdownItem) -> some View {
        Button {
            store.pin(item)
        } label: { Label("Feature in Widget", systemImage: "pin.fill") }
        Button {
            editingItem = item
            showingEditor = true
        } label: { Label("Edit…", systemImage: "pencil") }
        Button {
            store.duplicate(item)
        } label: { Label("Duplicate", systemImage: "doc.on.doc") }
        Divider()
        Button(role: .destructive) {
            store.delete(item)
        } label: { Label("Delete", systemImage: "trash") }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if let item = store.item(withID: store.selectedID) ?? store.featured {
            CountdownDetailView(item: item) {
                editingItem = item
                showingEditor = true
            }
        } else {
            WelcomeView(onCreate: {
                editingItem = nil
                showingEditor = true
            }, onLoadSample: {
                store.loadSampleExamRoutine()
            })
        }
    }
}

// MARK: - Detail dashboard

struct CountdownDetailView: View {
    let item: CountdownItem
    var onEdit: () -> Void
    @EnvironmentObject private var store: CountdownStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if item.isPast() {
                    ContentUnavailableView("This countdown has happened", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        tiles(at: context.date)
                    }
                }
                if !item.subtitle.isEmpty || !item.note.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        if !item.subtitle.isEmpty {
                            Label(item.subtitle, systemImage: "text.alignleft")
                        }
                        if !item.note.isEmpty {
                            Text(item.note)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.body)
                }
                upcomingList
                actions
                Spacer(minLength: 12)
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
        }
        .navigationTitle(item.titleOrFallback)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: item.iconName)
                .font(.system(size: 34))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(item.accent.color.gradient, in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.titleOrFallback)
                    .font(.title.bold())
                Text(item.formattedTargetDate)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                if store.isPinned(item) {
                    Label("Featured in widget & menu bar", systemImage: "pin.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(item.accent.color)
                }
            }
            Spacer()
        }
    }

    private func tiles(at date: Date) -> some View {
        let remaining = item.remaining(at: date)
        return HStack(spacing: 12) {
            tile(value: remaining.day ?? 0, label: "Days", color: item.accent.color)
            tile(value: remaining.hour ?? 0, label: "Hours", color: item.accent.color)
            tile(value: remaining.minute ?? 0, label: "Minutes", color: item.accent.color)
            tile(value: remaining.second ?? 0, label: "Seconds", color: item.accent.color)
        }
    }

    private func tile(value: Int, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value, format: .number)
                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())
            Text(label.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .glassCard(tint: color, cornerRadius: 14)
    }

    private var upcomingList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Coming up next")
                .font(.headline)
            let upcoming = CountdownStorage.upcomingItems(from: store.items, limit: 5)
            if upcoming.isEmpty {
                Text("Nothing else scheduled.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(upcoming) { next in
                    HStack(spacing: 10) {
                        Image(systemName: next.iconName)
                            .foregroundStyle(next.accent.color)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(next.titleOrFallback).lineLimit(1)
                            Text(next.formattedTargetDate)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if next.id == item.id {
                            Text("Viewing")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Button("View") { store.selectedID = next.id }
                            .buttonStyle(.borderless)
                            .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                onEdit()
            } label: { Label("Edit Countdown", systemImage: "pencil") }
            .buttonStyle(.borderedProminent)
            .tint(item.accent.color)

            if store.isPinned(item) {
                Button {
                    store.unpin()
                } label: { Label("Unpin from Widget", systemImage: "pin.slash") }
            } else {
                Button {
                    store.pin(item)
                } label: { Label("Feature in Widget", systemImage: "pin.fill") }
            }

            Button {
                store.duplicate(item)
            } label: { Label("Duplicate", systemImage: "doc.on.doc") }

            Spacer()

            Button(role: .destructive) {
                store.delete(item)
            } label: { Label("Delete", systemImage: "trash") }
        }
    }
}

// MARK: - Clean first-run welcome

struct WelcomeView: View {
    var onCreate: () -> Void
    var onLoadSample: () -> Void
    @EnvironmentObject private var store: CountdownStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 18) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 88, height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Time, made friendly.")
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        Text("Countdowns for exams, deadlines, birthdays: anything with a date that matters. Your list starts empty: add what you need, exactly how you want it.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        onCreate()
                    } label: {
                        Label("Create my first countdown", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Brand.indigo)
                    Button {
                        onLoadSample()
                    } label: {
                        Label("Load sample exam routine", systemImage: "graduationcap.fill")
                    }
                }
                Text("The sample is optional: 9 Honours 4th Year Accounting exams starting 10 Jan 2027, 1:00 PM. Skip it if it isn't yours.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    Label("Make it yours", systemImage: "slider.horizontal.3")
                        .font(.headline)
                    placementRow(icon: "menubar.rectangle", title: "Menu bar", text: store.preferences.showInMenuBar ? "On: your next countdown sits in the menu bar. Change its style in Settings (⌘,)." : "Off: turn it on in Settings (⌘,) under “Where your countdown appears”.")
                    placementRow(icon: "widget.small", title: "Desktop widget", text: "Click the date/time in the menu bar → Edit Widgets… → Countdown. Right-click the widget to pick which countdown it shows.")
                    placementRow(icon: "paintpalette.fill", title: "Look & feel", text: "Every countdown gets its own icon, colour and style (detailed tiles or minimal days-left) in the editor.\nSystem SF Pro, Light/Dark and Liquid Glass are honoured automatically.")
                }
                .padding(18)
                .glassCard(tint: Brand.indigo, cornerRadius: 16)
            }
            .padding(28)
            .frame(maxWidth: 720, alignment: .leading)
        }
    }

    private func placementRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Brand.indigo)
                .frame(width: 28, height: 28)
                .background(Brand.indigo.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Widget help

struct WidgetHelpView: View {
    @EnvironmentObject private var store: CountdownStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Add the widget to your desktop", systemImage: "widget.small")
                .font(.title2.bold())
            Text("macOS widgets live in Notification Center: pinned there, they are always one glance away.")
            steps
            Divider()
            HStack {
                Button("Reload Widgets") { store.reloadWidgets() }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 10) {
            step(1, "Click the date & time in the menu bar to open Notification Center.")
            step(2, "Scroll down and click “Edit Widgets…”.")
            step(3, "Find Daymark in the list, then add the Small, Medium or Large widget.")
            step(4, "Right-click the widget → “Edit Widget” to pick which countdown it shows (per-widget). Quick/default widgets follow the countdown you Pin in this app.")
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor, in: Circle())
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
