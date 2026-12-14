import Foundation
import SwiftUI

/// Accent colours offered in the app and (by raw value) in the widget.
enum AccentColorOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case blue, green, orange, red, purple, teal, pink, indigo

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .blue: return .blue
        case .green: return .green
        case .orange: return .orange
        case .red: return .red
        case .purple: return .purple
        case .teal: return .teal
        case .pink: return .pink
        case .indigo: return .indigo
        }
    }

    init?(widgetRawValue: String?) {
        guard let widgetRawValue else { return nil }
        self.init(rawValue: widgetRawValue)
    }
}

/// How a countdown renders in widgets.
enum CountdownStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case detailed = "Detailed"
    case minimal = "Minimal"

    var id: String { rawValue }
}

/// One countdown. This is the plug-and-play unit: exams, deadlines,
/// birthdays, launches: anything with a title, a date and a look.
struct CountdownItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    var id: UUID = UUID()
    var title: String
    var subtitle: String = ""
    var note: String = ""
    /// SF Symbol name, e.g. "graduationcap.fill".
    var iconName: String = "timer"
    var accent: AccentColorOption = .indigo
    var targetDate: Date
    /// Widget rendering + live seconds for this countdown.
    var style: CountdownStyle = .detailed
    var showSeconds: Bool = true

    init(
        id: UUID = UUID(),
        title: String,
        subtitle: String = "",
        note: String = "",
        iconName: String = "timer",
        accent: AccentColorOption = .indigo,
        targetDate: Date,
        style: CountdownStyle = .detailed,
        showSeconds: Bool = true
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.note = note
        self.iconName = iconName
        self.accent = accent
        self.targetDate = targetDate
        self.style = style
        self.showSeconds = showSeconds
    }

    // Tolerant decoding: older saves without style/showSeconds still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Countdown"
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        iconName = try c.decodeIfPresent(String.self, forKey: .iconName) ?? "timer"
        accent = try c.decodeIfPresent(AccentColorOption.self, forKey: .accent) ?? .indigo
        targetDate = try c.decode(Date.self, forKey: .targetDate)
        let rawStyle = try c.decodeIfPresent(String.self, forKey: .style) ?? ""
        style = rawStyle.localizedCaseInsensitiveContains("minimal") ? .minimal : .detailed
        showSeconds = try c.decodeIfPresent(Bool.self, forKey: .showSeconds) ?? true
    }

    var titleOrFallback: String { title.isEmpty ? "Countdown" : title }

    func isPast(at date: Date = .now) -> Bool { targetDate <= date }

    /// Day/hour/minute/second components remaining at `date` (all zero when past).
    func remaining(at date: Date) -> DateComponents {
        guard targetDate > date else {
            return DateComponents(day: 0, hour: 0, minute: 0, second: 0)
        }
        return Calendar.current.dateComponents([.day, .hour, .minute, .second], from: date, to: targetDate)
    }

    var formattedTargetDate: String {
        targetDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().hour().minute())
    }

    static let iconChoices: [String] = [
        "timer", "hourglass", "graduationcap.fill", "book.fill", "calendar",
        "flag.fill", "bell.fill", "star.fill", "target", "flame.fill",
        "briefcase.fill", "airplane", "gift.fill", "heart.fill", "trophy.fill",
    ]

    /// Blank template for the "New Countdown" sheet.
    static var template: CountdownItem {
        CountdownItem(
            title: "My Countdown",
            subtitle: "",
            iconName: "timer",
            accent: .indigo,
            targetDate: Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now.addingTimeInterval(7 * 86_400)
        )
    }
}
