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
    @FocusState private var titleFocused: Bool
    let isNew: Bool
    var onSave: (CountdownItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(item: CountdownItem, isNew: Bool, onSave: @escaping (CountdownItem) -> Void) {
        _draft = State(initialValue: item)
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
                    // Date only: the time-of-day is preserved, never asked about.
                    DatePicker("Countdown to", selection: $draft.targetDate, displayedComponents: [.date])
                    if let previewText {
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
        .frame(width: 520, height: 470)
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
