import ActivityKit
import Foundation

/// La Actividad en Vivo siempre refleja la nota que está «en vivo».
struct NoteActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var noteID: UUID
        var text: String
        var color: RGBColor
    }

    var startedAt: Date

    /// iOS retira la actividad de la Isla Dinámica tras 8 horas; en la pantalla
    /// bloqueada puede seguir hasta 4 horas más (12 en total).
    static let maxDuration: TimeInterval = 8 * 60 * 60

    var expiresAt: Date { startedAt.addingTimeInterval(Self.maxDuration) }
}
