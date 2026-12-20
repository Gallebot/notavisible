import ActivityKit
import AppIntents

/// Botón «Cerrar» de la Actividad en Vivo. Se ejecuta en el proceso de la app.
struct EndNoteActivityIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Cerrar nota en la Isla Dinámica"
    static let description = IntentDescription("Termina la Actividad en Vivo de la nota principal.")
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        for activity in Activity<NoteActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}
