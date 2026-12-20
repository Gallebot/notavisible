import Foundation

struct Note: Identifiable, Codable, Hashable {
    static let maxLength = 160

    var id = UUID()
    var text: String
    var createdAt = Date.now
    var updatedAt = Date.now
    /// Foto adjunta (nombre de archivo en `SharedStorage.imagesDirectory`).
    var imageName: String?
    /// Recordatorio vinculado en la app Recordatorios.
    var reminderID: String?
    /// Fecha en que se marcó como completada (aquí o en la app Recordatorios).
    var completedAt: Date?

    var isCompleted: Bool { completedAt != nil }

    /// Recorta espacios y limita al máximo permitido.
    static func sanitize(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    }
}

/// Todo lo que se guarda en disco: las notas y cuál se muestra en vivo.
struct NotesSnapshot: Codable {
    var notes: [Note] = []
    var selectedID: UUID?

    var selectedNote: Note? {
        notes.first { $0.id == selectedID }
    }
}
