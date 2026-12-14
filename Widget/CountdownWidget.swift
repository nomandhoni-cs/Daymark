import AppIntents
import Foundation
import SwiftUI
import WidgetKit

// MARK: - AppIntent configuration (per-widget editing)

enum WidgetAccentOption: String, AppEnum, CaseIterable {
    case blue, green, orange, red, purple, teal, pink, indigo

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Widget Colour")
    }

    static var caseDisplayRepresentations: [WidgetAccentOption: DisplayRepresentation] {
        [.blue: "Blue", .green: "Green", .orange: "Orange", .red: "Red",
         .purple: "Purple", .teal: "Teal", .pink: "Pink", .indigo: "Indigo"]
    }

    var accent: AccentColorOption {
        AccentColorOption(rawValue: rawValue) ?? .blue
    }
}

struct CountdownEntity: AppEntity, Identifiable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Countdown")
    }

    static var defaultQuery = CountdownEntityQuery()

    var id: String
    var title: String
    var targetDate: Date

    init(item: CountdownItem) {
        id = item.id.uuidString
        title = item.titleOrFallback
        targetDate = item.targetDate
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(targetDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))"
        )
    }
}

struct CountdownEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CountdownEntity] {
        CountdownStorage.loadItems()
            .filter { identifiers.contains($0.id.uuidString) }
            .map(CountdownEntity.init(item:))
    }

    func entities(matching string: String) async throws -> [CountdownEntity] {
        CountdownStorage.loadItems()
            .filter { $0.titleOrFallback.localizedCaseInsensitiveContains(string) }
            .map(CountdownEntity.init(item:))
    }

    func defaultResult() async -> CountdownEntity? {
        CountdownStorage.featuredItem(from: CountdownStorage.loadItems()).map(CountdownEntity.init(item:))
    }

    func suggestedEntities() async throws -> [CountdownEntity] {
        CountdownStorage.loadItems()
            .sorted { $0.targetDate < $1.targetDate }
            .map(CountdownEntity.init(item:))
    }
}

struct CountdownConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Daymark"
    static var description: IntentDescription = IntentDescription("Show a countdown of your choice.")

    @Parameter(title: "Countdown", description: "Which countdown this widget shows. Leave unset to follow the app's pinned countdown.")
    var countdown: CountdownEntity?

    @Parameter(title: "Widget Colour", description: "Overrides the countdown's own colour when set.")
    var accentOverride: WidgetAccentOption?
    // Deliberately no seconds/time options here: the widget stays calm:
    // Detailed countdowns simply tick, Minimal ones just show days left.
}

// MARK: - Timeline

struct CountdownEntry: TimelineEntry {
    var date: Date
    var item: CountdownItem
    var accent: AccentColorOption
    var showSeconds: Bool
    var upcoming: [CountdownItem]
    /// True on a clean install with no countdowns yet.
    var isEmptyState: Bool = false

    static var placeholder: CountdownEntry {
        let items = CountdownStorage.loadItems()
        let item = CountdownStorage.featuredItem(from: items) ?? CountdownItem.template
        return CountdownEntry(date: .now, item: item, accent: item.accent, showSeconds: true, upcoming: [], isEmptyState: items.isEmpty)
    }
}

struct CountdownProvider: AppIntentTimelineProvider {
    typealias Intent = CountdownConfigurationIntent
    typealias Entry = CountdownEntry

    func placeholder(in context: Context) -> Entry { .placeholder }

    func snapshot(for configuration: Intent, in context: Context) async -> Entry {
        makeEntry(configuration: configuration, date: .now)
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<Entry> {
        let now = Date.now
        var entries: [Entry] = [makeEntry(configuration: configuration, date: now)]

        // Refresh every minute so day/hour/minute tiles stay correct.
        // Seconds tick live inside the widget via Text(timerInterval:).
        for minute in 1...30 {
            let date = Calendar.current.date(byAdding: .minute, value: minute, to: now) ?? now.addingTimeInterval(Double(minute * 60))
            entries.append(makeEntry(configuration: configuration, date: date))
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    func recommendations() -> [AppIntentRecommendation<Intent>] {
        [AppIntentRecommendation(intent: CountdownConfigurationIntent(), description: "Next Countdown")]
    }

    private func makeEntry(configuration: Intent, date: Date) -> Entry {
        let items = CountdownStorage.loadItems()
        let item: CountdownItem
        if let selected = configuration.countdown,
           let match = items.first(where: { $0.id.uuidString == selected.id }) {
            item = match
        } else {
            item = CountdownStorage.featuredItem(from: items, at: date) ?? CountdownItem.template
        }
        return CountdownEntry(
            date: date,
            item: item,
            accent: configuration.accentOverride?.accent ?? item.accent,
            showSeconds: true,
            upcoming: CountdownStorage.upcomingItems(from: items, at: date, limit: 4),
            isEmptyState: items.isEmpty && configuration.countdown == nil
        )
    }
}

// MARK: - Widget view

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CountdownEntry

    var body: some View {
        Group {
            if entry.isEmptyState {
                emptyView
            } else {
                switch family {
                case .systemLarge: largeView
                case .systemMedium: mediumView
                default: smallView
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    /// Seconds are display, never a setting: Detailed countdowns tick live,
    /// Minimal ones stay calm. No selector anywhere.
    private var effectiveShowSeconds: Bool {
        entry.item.style == .detailed
    }

    private var emptyView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "hourglass")
                    .foregroundStyle(Brand.indigo)
                Text("Daymark")
                    .font(.headline)
            }
            Text("No countdowns yet.\nOpen Daymark to create your first one.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding()
    }

    private var remaining: DateComponents { entry.item.remaining(at: entry.date) }
    private var isPast: Bool { entry.item.isPast(at: entry.date) }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: entry.item.iconName)
                .foregroundStyle(entry.accent.color)
            Text(entry.item.titleOrFallback)
                .font(.headline)
                .lineLimit(1)
            Spacer()
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            if isPast {
                Text("Happened")
                    .font(.title2.bold())
                Text(entry.item.formattedTargetDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(remaining.day ?? 0, format: .number)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(entry.accent.color)
                    Text("days left")
                        .font(.subheadline.weight(.semibold))
                    Text(entry.item.formattedTargetDate)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if effectiveShowSeconds, !isPast {
                    liveTimer
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if isPast {
                Text("Happened • \(entry.item.formattedTargetDate)")
                    .font(.title3.bold())
            } else if entry.item.style == .minimal {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(remaining.day ?? 0, format: .number)
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(entry.accent.color)
                    Text("days left • \(entry.item.formattedTargetDate)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                HStack(spacing: 10) {
                    tile(value: remaining.day ?? 0, label: "Days")
                    tile(value: remaining.hour ?? 0, label: "Hours")
                    tile(value: remaining.minute ?? 0, label: "Mins")
                    if effectiveShowSeconds {
                        liveSecondsTile
                    }
                }
                Text(entry.item.formattedTargetDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
    }

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if isPast {
                Text("Happened • \(entry.item.formattedTargetDate)")
                    .font(.title3.bold())
            } else {
                HStack(spacing: 10) {
                    tile(value: remaining.day ?? 0, label: "Days")
                    tile(value: remaining.hour ?? 0, label: "Hours")
                    tile(value: remaining.minute ?? 0, label: "Mins")
                    if effectiveShowSeconds {
                        liveSecondsTile
                    }
                }
            }
            Divider()
            Text("COMING UP")
                .font(.caption2.weight(.bold))
                .tracking(1)
                .foregroundStyle(.secondary)
            ForEach(entry.upcoming) { item in
                HStack(spacing: 8) {
                    Image(systemName: item.iconName)
                        .foregroundStyle(item.accent.color)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.titleOrFallback)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                        Text(item.formattedTargetDate)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(item.remaining(at: entry.date).day ?? 0)d")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(item.accent.color)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
    }

    private func tile(value: Int, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number)
                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(entry.accent.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Seconds tile that ticks every second without a timeline reload
    /// (system-rendered `Text(timerInterval:)` per WidgetKit docs).
    private var liveSecondsTile: some View {
        VStack(spacing: 2) {
            Text(timerInterval: entry.date...entry.item.targetDate, countsDown: true, showsHours: false)
                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                .frame(width: 64)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("SEC")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(entry.accent.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
    }

    private var liveTimer: some View {
        Text(timerInterval: entry.date...entry.item.targetDate, countsDown: true, showsHours: true)
            .font(.subheadline.monospacedDigit().weight(.semibold))
            .foregroundStyle(entry.accent.color)
            .frame(width: 110, alignment: .leading)
            .multilineTextAlignment(.leading)
            .lineLimit(1)
    }
}

// MARK: - Widget + bundle

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "CountdownWidget", intent: CountdownConfigurationIntent.self, provider: CountdownProvider()) { entry in
            CountdownWidgetView(entry: entry)
        }
        .configurationDisplayName("Daymark")
        .description("Days, hours and minutes until exams, deadlines or anything that matters.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct CountdownWidgetBundle: WidgetBundle {
    var body: some Widget {
        CountdownWidget()
    }
}
