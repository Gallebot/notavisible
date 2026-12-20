import SwiftUI

struct ContentView: View {
    @Environment(NoteStore.self) private var store
    @Environment(NotificationManager.self) private var notifications
    @Environment(RemindersService.self) private var reminders
    @Environment(AppSettings.self) private var settings
    @State private var query = ""
    @State private var editor: EditorTarget?
    @State private var sheet: Sheet?
    @State private var pendingDeletion: Note?

    private enum Sheet: Identifiable {
        case settings, intro, importReminders
        var id: Self { self }
    }

    var body: some View {
        let results = store.results(for: query)

        NavigationStack {
            List {
                if query.isEmpty, let live = store.selectedNote {
                    LiveSection(note: live) { editor = .existing(live.id) }
                }

                if query.isEmpty, !notifications.endless.isEmpty {
                    EndlessSection()
                }

                if !results.isEmpty {
                    Section(query.isEmpty ? "Notas" : "Resultados") {
                        ForEach(results) { note in
                            row(for: note)
                        }
                    }
                }

                ForEach(errors, id: \.self) { error in
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
            }
            .overlay {
                if store.notes.isEmpty {
                    ContentUnavailableView {
                        Label("Sin notas", systemImage: "pin")
                    } description: {
                        Text("Toca + para crear una nota breve o importa tus pendientes de Recordatorios.")
                    }
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("reReminder")
            .searchable(text: $query, prompt: "Buscar")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Ajustes", systemImage: "gearshape") { sheet = .settings }
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Importar de Recordatorios", systemImage: "checklist") { sheet = .importReminders }
                    Button("Nueva nota", systemImage: "plus") { editor = .new }
                }
            }
            .sheet(item: $editor) { target in
                NoteEditorView(target: target)
            }
            .sheet(item: $sheet, onDismiss: { settings.didShowIntro = true }) { sheet in
                switch sheet {
                case .settings: SettingsView()
                case .intro: HowItWorksView()
                case .importReminders: ReminderImportView()
                }
            }
            .deleteConfirmation($pendingDeletion)
            .onOpenURL { url in
                if let id = DeepLink.noteID(from: url) { open(id) }
            }
            .onChange(of: notifications.openedNoteID) { _, id in
                if let id { open(id) }
                notifications.openedNoteID = nil
            }
            .task { await notifications.refreshEndless() }
            .onAppear {
                if !settings.didShowIntro { sheet = .intro }
            }
        }
    }

    private var errors: [String] {
        [store.saveError, notifications.errorMessage, reminders.errorMessage].compactMap { $0 }
    }

    private func open(_ id: UUID) {
        guard store.note(id: id) != nil else { return }
        query = ""
        sheet = nil
        editor = .existing(id)
    }

    private func row(for note: Note) -> some View {
        let isPrincipal = note.id == store.selectedID
        return Button {
            editor = .existing(note.id)
        } label: {
            NoteRow(
                note: note,
                isPrincipal: isPrincipal,
                isLive: store.isLive(note.id),
                isEndless: notifications.endless.contains { $0.noteID == note.id }
            )
        }
        .tint(.primary)
        .swipeActions(edge: .leading) {
            Button("En vivo", systemImage: "pin.fill") {
                Task { await store.startLive(note.id) }
            }
            .tint(.red)
            Button("Único", systemImage: "bell.fill") {
                Task { await notifications.sendSingle(note, imageURL: store.imageURL(for: note)) }
            }
            .tint(.blue)
        }
        .swipeActions(edge: .trailing) {
            Button("Borrar", systemImage: "trash") { pendingDeletion = note }
                .tint(.red)
            completionButton(for: note)
                .tint(.green)
        }
        .contextMenu {
            Button("En vivo", systemImage: "pin.fill") {
                Task { await store.startLive(note.id) }
            }
            Button("Único", systemImage: "bell") {
                Task { await notifications.sendSingle(note, imageURL: store.imageURL(for: note)) }
            }
            Menu("Infinito", systemImage: "repeat") {
                ForEach(NotificationManager.endlessIntervals, id: \.self) { interval in
                    Button("Cada \(NotificationManager.label(for: interval))") {
                        Task {
                            await notifications.startEndless(note, imageURL: store.imageURL(for: note), every: interval)
                        }
                    }
                }
            }
            .disabled(notifications.endless.count >= NotificationManager.endlessLimit)
            if isPrincipal {
                Button("Quitar de En vivo", systemImage: "pin.slash") { store.setPrincipal(nil) }
            }
            completionButton(for: note)
            Divider()
            Button("Borrar", systemImage: "trash", role: .destructive) { pendingDeletion = note }
        }
    }

    private func completionButton(for note: Note) -> some View {
        Button(
            note.isCompleted ? "Reabrir" : "Completar",
            systemImage: note.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.circle"
        ) {
            store.setCompleted(note.id, !note.isCompleted)
            Task { await reminders.setCompleted(!note.isCompleted, for: note) }
        }
    }
}

private struct NoteRow: View {
    let note: Note
    let isPrincipal: Bool
    let isLive: Bool
    let isEndless: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                if isPrincipal {
                    Image(systemName: "pin.fill").font(.footnote).foregroundStyle(.red)
                } else if note.isCompleted {
                    Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(.green)
                } else {
                    Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(.tertiary)
                }
            }
            .frame(width: 16)
            VStack(alignment: .leading, spacing: 4) {
                Text(note.text)
                    .lineLimit(3)
                    .strikethrough(note.isCompleted)
                    .foregroundStyle(note.isCompleted ? .secondary : .primary)
                HStack(spacing: 6) {
                    Text(note.updatedAt, format: .relative(presentation: .named))
                    if isLive { Text("· En vivo") }
                    if isEndless { Image(systemName: "repeat") }
                    if note.imageName != nil { Image(systemName: "photo") }
                    if note.reminderID != nil { Image(systemName: "checklist") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Vista previa de la tarjeta y control de la Actividad en Vivo.
private struct LiveSection: View {
    let note: Note
    let onEdit: () -> Void
    @Environment(NoteStore.self) private var store
    @Environment(LiveActivityController.self) private var liveActivity
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Section {
            Button(action: onEdit) {
                ReminderCardPreview(text: note.text, color: settings.liveColor)
            }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            if let activity = liveActivity.activity {
                LabeledContent {
                    if activity.attributes.expiresAt > .now {
                        Text("hasta \(activity.attributes.expiresAt, style: .time)")
                    } else {
                        Text("Vencida")
                    }
                } label: {
                    Label("En la Isla Dinámica", systemImage: "capsule.fill")
                }
                Button("Terminar", systemImage: "xmark.circle", role: .destructive) {
                    Task { await liveActivity.end() }
                }
            } else {
                Button("Mostrar en vivo", systemImage: "pin.fill") {
                    Task { await store.startLive(note.id) }
                }
                .disabled(!liveActivity.activitiesEnabled)
            }
        } header: {
            Text("En vivo")
        } footer: {
            if let error = liveActivity.errorMessage {
                Text(error).foregroundStyle(.red)
            } else if !liveActivity.activitiesEnabled {
                Text("Activa las Actividades en Vivo en Ajustes > reReminder.")
            } else {
                Text("Cada activación dura hasta 12 horas (8 en la Isla Dinámica). Si otra app tiene una actividad, iOS decide cuál mostrar.")
            }
        }
    }
}

private struct EndlessSection: View {
    @Environment(NotificationManager.self) private var notifications

    var body: some View {
        Section {
            ForEach(notifications.endless) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.text).lineLimit(2)
                        Text("Cada \(NotificationManager.label(for: item.interval))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Detener") {
                        Task { await notifications.stopEndless(item.id) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
            }
            Button("Forzar cierre de todos los Infinitos", role: .destructive) {
                Task { await notifications.forceCloseAllEndless() }
            }
        } header: {
            Text("Infinitos (\(notifications.endless.count)/\(NotificationManager.endlessLimit))")
        }
    }
}
