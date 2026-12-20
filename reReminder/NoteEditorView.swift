import PhotosUI
import SwiftUI

enum EditorTarget: Identifiable, Hashable {
    case new
    case existing(UUID)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let id): id.uuidString
        }
    }
}

struct NoteEditorView: View {
    let target: EditorTarget

    @Environment(NoteStore.self) private var store
    @Environment(NotificationManager.self) private var notifications
    @Environment(RemindersService.self) private var reminders
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var imageData: Data?
    @State private var imageChanged = false
    @State private var photoItem: PhotosPickerItem?
    @State private var endlessInterval: TimeInterval = 900
    @State private var hasDueDate = false
    @State private var dueDate = Date.now.addingTimeInterval(3600)
    @State private var pendingDeletion: Note?
    @FocusState private var isFocused: Bool

    private enum Action {
        case live, single, endless, reminders
    }

    private var existing: Note? {
        if case .existing(let id) = target { store.note(id: id) } else { nil }
    }

    private var isEmpty: Bool { Note.sanitize(text).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Escribe una nota breve", text: $text, axis: .vertical)
                        .font(.title3)
                        .lineLimit(3...8)
                        .focused($isFocused)
                        .onChange(of: text) { _, newValue in
                            if newValue.count > Note.maxLength {
                                text = String(newValue.prefix(Note.maxLength))
                            }
                        }
                } footer: {
                    Text("\(text.count)/\(Note.maxLength)")
                        .monospacedDigit()
                        .foregroundStyle(text.count >= Note.maxLength ? .orange : .secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                photoSection
                sendSection
                remindersSection

                if let existing {
                    Section {
                        Button(
                            existing.isCompleted ? "Reabrir nota" : "Marcar como completada",
                            systemImage: existing.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.circle"
                        ) {
                            toggleCompleted(existing)
                        }
                        Button("Borrar nota", role: .destructive) { pendingDeletion = existing }
                    }
                }
            }
            .navigationTitle(existing == nil ? "Nueva nota" : "Editar nota")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        persist()
                        dismiss()
                    }
                    .disabled(isEmpty)
                }
            }
            .deleteConfirmation($pendingDeletion) { dismiss() }
            .onAppear(perform: load)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let jpeg = NoteStore.jpeg(from: data) {
                        imageData = jpeg
                        imageChanged = true
                    }
                    photoItem = nil
                }
            }
        }
        // Un toque fuera de la hoja no debe descartar lo escrito.
        .interactiveDismissDisabled(text != (existing?.text ?? "") || imageChanged)
    }

    private var photoSection: some View {
        Section {
            if let data = imageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 180)
                    .clipShape(.rect(cornerRadius: 12))
                    .frame(maxWidth: .infinity)
                Button("Quitar foto", systemImage: "trash", role: .destructive) {
                    imageData = nil
                    imageChanged = true
                }
            }
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label(imageData == nil ? "Adjuntar foto" : "Cambiar foto", systemImage: "photo")
            }
        } header: {
            Text("Foto")
        } footer: {
            Text("Se ve al mantener pulsada una notificación Única o Infinita.")
        }
    }

    private var sendSection: some View {
        Section {
            Button("En vivo", systemImage: "pin.fill") { perform(.live) }
            Button("Único: enviar notificación", systemImage: "bell") { perform(.single) }
            Picker("Repetir cada", selection: $endlessInterval) {
                ForEach(NotificationManager.endlessIntervals, id: \.self) { interval in
                    Text(NotificationManager.label(for: interval)).tag(interval)
                }
            }
            Button("Infinito: iniciar", systemImage: "repeat") { perform(.endless) }
                .disabled(notifications.endless.count >= NotificationManager.endlessLimit)
        } header: {
            Text("Enviar")
        } footer: {
            Text("Se guarda la nota y se envía. Infinitos activos: \(notifications.endless.count)/\(NotificationManager.endlessLimit).")
        }
        .disabled(isEmpty)
    }

    private var remindersSection: some View {
        Section {
            if existing?.reminderID != nil {
                Label("Vinculada con Recordatorios", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            Toggle("Fecha y hora", isOn: $hasDueDate)
            if hasDueDate {
                DatePicker("Aviso", selection: $dueDate)
            }
            Button(
                existing?.reminderID == nil ? "Guardar en Recordatorios" : "Actualizar en Recordatorios",
                systemImage: "checklist"
            ) { perform(.reminders) }
        } header: {
            Text("Recordatorios")
        } footer: {
            Text("La app Recordatorios te avisará en la fecha elegida, también en tus otros dispositivos.")
        }
        .disabled(isEmpty)
    }

    private func load() {
        switch target {
        case .new:
            isFocused = true
        case .existing(let id):
            guard let note = store.note(id: id) else { return dismiss() }
            text = note.text
            imageData = store.imageURL(for: note).flatMap { try? Data(contentsOf: $0) }
        }
    }

    /// Guarda los cambios y devuelve la nota resultante.
    @discardableResult
    private func persist() -> Note? {
        let image: ImageEdit = imageChanged ? imageData.map { .set($0) } ?? .removed : .unchanged
        switch target {
        case .new:
            return store.add(text, image: image)
        case .existing(let id):
            store.update(id, text: text, image: image)
            guard let note = store.note(id: id) else { return nil }
            reminders.updateTitleIfLinked(note)
            return note
        }
    }

    private func toggleCompleted(_ note: Note) {
        persist()
        store.setCompleted(note.id, !note.isCompleted)
        Task { await reminders.setCompleted(!note.isCompleted, for: note) }
        dismiss()
    }

    private func perform(_ action: Action) {
        guard let note = persist() else { return }
        let imageURL = store.imageURL(for: note)
        Task {
            switch action {
            case .live:
                await store.startLive(note.id)
            case .single:
                await notifications.sendSingle(note, imageURL: imageURL)
            case .endless:
                await notifications.startEndless(note, imageURL: imageURL, every: endlessInterval)
            case .reminders:
                if let reminderID = await reminders.save(note, dueDate: hasDueDate ? dueDate : nil) {
                    store.linkReminder(reminderID, to: note.id)
                }
            }
            dismiss()
        }
    }
}

/// Confirmación de borrado compartida por la lista y el editor.
private struct DeleteConfirmation: ViewModifier {
    @Binding var note: Note?
    let onDeleted: () -> Void
    @Environment(NoteStore.self) private var store
    @Environment(NotificationManager.self) private var notifications

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "¿Borrar esta nota?",
            isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } }),
            titleVisibility: .visible,
            presenting: note
        ) { note in
            Button("Borrar", role: .destructive) {
                store.delete(note.id)
                Task { await notifications.stopEndless(forNote: note.id) }
                onDeleted()
            }
        } message: { note in
            Text(message(for: note))
        }
    }

    private func message(for note: Note) -> String {
        var parts = [store.isLive(note.id)
            ? "Está en vivo: se cerrará la sesión y se eliminará la nota."
            : "Esta acción no se puede deshacer."]
        if notifications.endless.contains(where: { $0.noteID == note.id }) {
            parts.append("Sus Infinitos se detendrán.")
        }
        if note.reminderID != nil {
            parts.append("El recordatorio en la app Recordatorios se conservará.")
        }
        return parts.joined(separator: " ")
    }
}

extension View {
    func deleteConfirmation(_ note: Binding<Note?>, onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(DeleteConfirmation(note: note, onDeleted: onDeleted))
    }
}
