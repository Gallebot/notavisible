import Foundation
import Observation
import UIKit

enum ImageEdit {
    case unchanged
    case set(Data)
    case removed
}

/// Fuente de verdad de las notas. Cada cambio se guarda en disco y sincroniza
/// la Actividad en Vivo con la nota que está en vivo.
@MainActor @Observable
final class NoteStore {
    private(set) var notes: [Note]
    private(set) var selectedID: UUID?
    private(set) var saveError: String?

    @ObservationIgnored let liveActivity: LiveActivityController
    @ObservationIgnored let settings: AppSettings

    init(liveActivity: LiveActivityController, settings: AppSettings) {
        self.liveActivity = liveActivity
        self.settings = settings
        let snapshot = SharedStorage.load()
        notes = snapshot.notes
        selectedID = snapshot.selectedID
        reconcile()
    }

    var selectedNote: Note? {
        notes.first { $0.id == selectedID }
    }

    func note(id: UUID) -> Note? {
        notes.first { $0.id == id }
    }

    func note(reminderID: String) -> Note? {
        notes.first { $0.reminderID == reminderID }
    }

    func results(for query: String) -> [Note] {
        // Pendientes primero; las completadas al final.
        let sorted = notes.sorted {
            $0.isCompleted != $1.isCompleted ? !$0.isCompleted : $0.updatedAt > $1.updatedAt
        }
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return sorted }
        return sorted.filter { $0.text.localizedStandardContains(query) }
    }

    /// Indica si la nota se está mostrando ahora como Actividad en Vivo.
    func isLive(_ id: UUID) -> Bool {
        liveActivity.activity?.content.state.noteID == id
    }

    func imageURL(for note: Note) -> URL? {
        note.imageName.map { SharedStorage.imagesDirectory.appending(path: $0) }
    }

    @discardableResult
    func add(_ text: String, image: ImageEdit = .unchanged, reminderID: String? = nil) -> Note? {
        let text = Note.sanitize(text)
        guard !text.isEmpty else { return nil }
        notes.append(Note(text: text, reminderID: reminderID))
        apply(image, at: notes.count - 1)
        persist()
        return notes.last
    }

    func update(_ id: UUID, text: String, image: ImageEdit) {
        let text = Note.sanitize(text)
        guard !text.isEmpty, let index = notes.firstIndex(where: { $0.id == id }) else { return }
        if notes[index].text != text {
            notes[index].text = text
            notes[index].updatedAt = .now
        }
        apply(image, at: index)
        persist()
    }

    func linkReminder(_ reminderID: String, to id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].reminderID = reminderID
        persist()
    }

    func setPrincipal(_ id: UUID?) {
        selectedID = id
        persist()
    }

    /// Pone la nota en vivo: la muestra en la Isla Dinámica, la pantalla bloqueada y el Apple Watch.
    func startLive(_ id: UUID) async {
        guard notes.contains(where: { $0.id == id }) else { return }
        setPrincipal(id)
        if !liveActivity.isActive, let note = selectedNote {
            await liveActivity.start(with: note, color: settings.liveColor)
        }
    }

    /// Marca o reabre la nota. Si estaba en vivo, termina la Actividad en Vivo.
    func setCompleted(_ id: UUID, _ completed: Bool) {
        guard let index = notes.firstIndex(where: { $0.id == id }),
              markCompleted(at: index, completed)
        else { return }
        persist()
    }

    /// Refleja en las notas lo completado o reabierto en la app Recordatorios.
    func syncCompletion(with states: [String: Bool]) {
        var changed = false
        for index in notes.indices {
            guard let reminderID = notes[index].reminderID, let completed = states[reminderID] else { continue }
            changed = markCompleted(at: index, completed) || changed
        }
        if changed { persist() }
    }

    func delete(_ id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        removeImage(named: notes[index].imageName)
        notes.remove(at: index)
        if selectedID == id { selectedID = nil }
        persist()
    }

    /// Al volver a primer plano: alinea la actividad con lo guardado (p. ej. tras reiniciar).
    func reconcile() {
        liveActivity.refresh()
        syncLive()
    }

    func syncLive() {
        liveActivity.requestSync(to: selectedNote, color: settings.liveColor)
    }

    private func persist() {
        do {
            try SharedStorage.save(NotesSnapshot(notes: notes, selectedID: selectedID))
            saveError = nil
        } catch {
            saveError = "No se pudo guardar: \(error.localizedDescription)"
        }
        syncLive()
    }

    /// Devuelve `true` si cambió el estado.
    private func markCompleted(at index: Int, _ completed: Bool) -> Bool {
        guard notes[index].isCompleted != completed else { return false }
        notes[index].completedAt = completed ? .now : nil
        if completed, selectedID == notes[index].id { selectedID = nil }
        return true
    }

    private func apply(_ edit: ImageEdit, at index: Int) {
        switch edit {
        case .unchanged:
            return
        case .removed:
            removeImage(named: notes[index].imageName)
            notes[index].imageName = nil
        case .set(let data):
            removeImage(named: notes[index].imageName)
            let name = "\(notes[index].id.uuidString)-\(UUID().uuidString.prefix(8)).jpg"
            do {
                try FileManager.default.createDirectory(at: SharedStorage.imagesDirectory, withIntermediateDirectories: true)
                try data.write(to: SharedStorage.imagesDirectory.appending(path: name), options: .atomic)
                notes[index].imageName = name
            } catch {
                saveError = "No se pudo guardar la foto: \(error.localizedDescription)"
            }
        }
        notes[index].updatedAt = .now
    }

    private func removeImage(named name: String?) {
        guard let name else { return }
        try? FileManager.default.removeItem(at: SharedStorage.imagesDirectory.appending(path: name))
    }

    /// Reduce la foto a un JPEG razonable para guardarla y adjuntarla a notificaciones.
    static func jpeg(from data: Data, maxDimension: CGFloat = 1600) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxDimension / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}
