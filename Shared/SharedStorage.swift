import Foundation

/// Almacenamiento local en JSON. Usa el contenedor del App Group si está firmado,
/// para que futuras extensiones (widgets) puedan leer las notas.
enum SharedStorage {
    static let appGroupID = "group.com.gallebot.rereminder"
    private static let fileName = "notas.json"

    static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? .applicationSupportDirectory
    }

    static var fileURL: URL { containerURL.appending(path: fileName) }
    static var imagesDirectory: URL { containerURL.appending(path: "Fotos") }

    static func load() -> NotesSnapshot {
        guard let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder().decode(NotesSnapshot.self, from: data)
        else { return NotesSnapshot() }
        return snapshot
    }

    static func save(_ snapshot: NotesSnapshot) throws {
        try FileManager.default.createDirectory(at: containerURL, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
