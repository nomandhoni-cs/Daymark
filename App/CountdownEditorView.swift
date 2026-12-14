import SwiftUI

/// Create/edit sheet: Apple-simple by design:
///
/// The common path is two things only: a title and a day.
/// No time-of-day selector, no seconds anything: those were friction
/// nobody asked for. Optional details and appearance sit one level
/// deeper (disclosure/section), and the result previews live as you type.
struct CountdownEditorView: View {
    @State private var draft: CountdownItem
    @State private var showingDetails = false
    @State private var displayedMonth: Date
    @FocusState private var titleFocused: Bool
    let isNew: Bool
    var onSave: (CountdownItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(item: CountdownItem, isNew: Bool, onSave: @escaping (CountdownItem) -> Void) {
        _draft = State(initialValue: item)
        let month = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: item.targetDate)) ?? item.targetDate
        _displayedMonth = State(initialValue: month)
        self.isNew = isNew
        self.onSave = onSave
    }

    private var trimmedTitle: String {
        draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool { !trimmedTitle.isEmpty }

    /// Instant, continuous feedback while picking the day (Apple: respond during the interaction).
    private var previewText: String? {
        guard !draft.isPast() else { return "That day has already passed." }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: Calendar.current.startOfDay(for: draft.targetDate)).day ?? 0
        switch days {
        case 0: return "That's today."
        case 1: return "That's tomorrow: 1 day to go."
        default: return "That's \(days) days away."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    TextField("Title", text: $draft.title, prompt: Text("e.g. Accounting Theory Exam"))
                        .focused($titleFocused)
                        .onSubmit(save)

                    // Inline calendar: no floating popover, no time picker.
                    // Picking a day is one click, right where the form is.
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Countdown to")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            // The full date, never truncated.
                            Text(draft.targetDate.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Brand.indigo)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        calendarView
                        quickPickRow
                    }

                    if trimmedTitle.isEmpty {
                        // Specific, not generic: say exactly what is missing.
                        Text("Give your countdown a name to continue.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if let previewText {
                        Text(previewText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .contentTransition(reduceMotion ? .opacity : .numericText())
                    }

                    DisclosureGroup("Add details (optional)", isExpanded: $showingDetails) {
                        TextField("Subtitle", text: $draft.subtitle, prompt: Text("e.g. Paper 242501"))
                        TextField("Note", text: $draft.note, prompt: Text("Anything to remember"), axis: .vertical)
                            .lineLimit(2...4)
                    }
                }

                Section("Appearance") {
                    // Direct-manipulation icon grid: tap, done. No explainer copy.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 8) {
                        ForEach(CountdownItem.iconChoices, id: \.self) { name in
                            Button {
                                animate { draft.iconName = name }
                            } label: {
                                Image(systemName: name)
                                    .font(.title3)
                                    .foregroundStyle(draft.iconName == name ? Color.white : draft.accent.color)
                                    .frame(width: 44, height: 44)
                                    .background(draft.iconName == name ? draft.accent.color : Color(nsColor: .controlBackgroundColor),
                                                in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .help(name)
                            .accessibilityLabel(name)
                            .accessibilityAddTraits(draft.iconName == name ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 2)

                    // Colour dots: one-tap, no dropdown selector.
                    HStack(spacing: 10) {
                        ForEach(AccentColorOption.allCases) { option in
                            Button {
                                animate { draft.accent = option }
                            } label: {
                                ZStack {
                                    Circle().fill(option.color)
                                    if draft.accent == option {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .frame(width: 28, height: 28)
                                .overlay {
                                    Circle().strokeBorder(.white.opacity(draft.accent == option ? 0.9 : 0), lineWidth: 2)
                                }
                            }
                            .buttonStyle(.plain)
                            .help(option.title)
                            .accessibilityLabel(option.title)
                            .accessibilityAddTraits(draft.accent == option ? [.isSelected] : [])
                        }
                        Spacer()
                        Picker("Style", selection: $draft.style) {
                            ForEach(CountdownStyle.allCases) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 180)
                        .help("Detailed shows day, hour and minute tiles. Minimal shows just days left.")
                    }
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(isNew ? "Add Countdown" : "Save") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
            .padding(16)
        }
        .frame(width: 560, height: 720)
        .onAppear { titleFocused = true }
    }

    private func save() {
        guard canSave else { return }
        var result = draft
        result.title = trimmedTitle
        result.showSeconds = true // internal default: never surfaced as a selector
        onSave(result)
        dismiss()
    }

    // MARK: - Inline calendar

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 1 // Sunday
        cal.locale = .current
        return cal
    }

    /// 42 days (6 rows) so the calendar never jumps in height between months.
    private var monthDays: [Date] {
        let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) ?? displayedMonth
        let weekday = calendar.component(.weekday, from: firstOfMonth) // 1 = Sunday
        let gridStart = calendar.date(byAdding: .day, value: -(weekday - 1), to: calendar.startOfDay(for: firstOfMonth)) ?? firstOfMonth
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: gridStart) }
    }

    private var calendarView: some View {
        VStack(spacing: 8) {
            HStack {
                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                    .font(.headline)
                Spacer()
                monthButton(systemImage: "chevron.left", label: "Previous month") { moveMonth(by: -1) }
                monthButton(systemImage: "chevron.right", label: "Next month") { moveMonth(by: 1) }
            }

            HStack(spacing: 4) {
                ForEach(Array(calendar.veryShortStandaloneWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(monthDays, id: \.self) { day in
                    dayCell(day)
                }
            }
            .id(displayedMonth)
            .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
    }

    // One-tap shortcuts for the common cases. The calendar stays the source of truth.
    private var quickPickRow: some View {
        HStack(spacing: 8) {
            quickChip("Today", daysFromNow: 0)
            quickChip("Tomorrow", daysFromNow: 1)
            quickChip("In 7 days", daysFromNow: 7)
            quickChip("In 30 days", daysFromNow: 30)
            Spacer()
        }
    }

    private func quickChip(_ title: String, daysFromNow days: Int) -> some View {
        Button {
            animate {
                if let target = calendar.date(byAdding: .day, value: days, to: .now) {
                    selectDay(target)
                }
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
                .overlay { Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set countdown to \(title.lowercased())")
    }

    private func monthButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Brand.indigo)
        .accessibilityLabel(label)
    }

    private func dayCell(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: draft.targetDate)
        let isToday = calendar.isDateInToday(day)
        let inDisplayedMonth = calendar.isDate(day, equalTo: displayedMonth, toGranularity: .month)
        let isPast = day < calendar.startOfDay(for: .now)

        return Button {
            animate { selectDay(day) }
        } label: {
            ZStack {
                if isSelected {
                    Circle().fill(Brand.indigo)
                        .frame(width: 40, height: 40)
                }
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(.body, design: .rounded).monospacedDigit().weight(isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(dayForeground(isSelected: isSelected, isToday: isToday, inMonth: inDisplayedMonth, past: isPast))
            }
            .frame(width: 40, height: 40)
            .overlay {
                if isToday && !isSelected {
                    Circle().strokeBorder(Brand.indigo.opacity(0.55), lineWidth: 1.5)
                        .padding(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityValue(isToday ? "Today" : "")
    }

    private func dayForeground(isSelected: Bool, isToday: Bool, inMonth: Bool, past: Bool) -> Color {
        if isSelected { return .white }
        if isToday { return Brand.indigo }
        if !inMonth { return Color.secondary.opacity(0.45) }
        if past { return Color.secondary.opacity(0.75) }
        return Color.primary
    }

    /// Sets the day, preserving the existing time-of-day (never asked about).
    private func selectDay(_ day: Date) {
        var comps = calendar.dateComponents([.hour, .minute, .second], from: draft.targetDate)
        let picked = calendar.dateComponents([.year, .month, .day], from: day)
        comps.year = picked.year; comps.month = picked.month; comps.day = picked.day
        if let updated = calendar.date(from: comps) {
            draft.targetDate = updated
            displayedMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: updated)) ?? updated
        }
    }

    private func moveMonth(by months: Int) {
        animate {
            if let next = calendar.date(byAdding: .month, value: months, to: displayedMonth) {
                displayedMonth = next
            }
        }
    }

    /// Critically damped spring (response 0.35): graceful, no overshoot;
    /// cross-fade only when the user prefers reduced motion.
    private func animate(_ changes: @escaping () -> Void) {
        if reduceMotion {
            changes()
        } else {
            withAnimation(.spring(response: 0.35, dampingFraction: 1.0)) { changes() }
        }
    }
}
