import ActivityKit
import Foundation
import Observation

/// Gestiona la única Actividad en Vivo de la app, que siempre muestra la nota en vivo.
@MainActor @Observable
final class LiveActivityController {
    typealias NoteActivity = Activity<NoteActivityAttributes>

    private(set) var activity: NoteActivity?
    private(set) var activitiesEnabled = true
    var errorMessage: String?

    @ObservationIgnored private var syncTask: Task<Void, Never>?

    init() {
        refresh()
        Task { await observeActivityUpdates() }
    }

    var isActive: Bool { activity != nil }

    func refresh() {
        activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        activity = NoteActivity.activities.first {
            $0.activityState == .active || $0.activityState == .stale
        }
    }

    func start(with note: Note, color: RGBColor) async {
        errorMessage = nil
        await endAll()
        refresh()
        guard activitiesEnabled else {
            errorMessage = "Las Actividades en Vivo están desactivadas en Ajustes > reReminder."
            return
        }
        let attributes = NoteActivityAttributes(startedAt: .now)
        do {
            let activity = try NoteActivity.request(
                attributes: attributes,
                content: content(for: note, color: color, attributes: attributes),
                pushType: nil
            )
            self.activity = activity
            observeState(of: activity)
        } catch {
            errorMessage = "No se pudo iniciar la Actividad en Vivo: \(error.localizedDescription)"
        }
    }

    func end() async {
        await endAll()
        activity = nil
    }

    /// Encola una sincronización para que las actualizaciones se apliquen en orden.
    func requestSync(to note: Note?, color: RGBColor) {
        let previous = syncTask
        syncTask = Task {
            await previous?.value
            await sync(to: note, color: color)
        }
    }

    private func sync(to note: Note?, color: RGBColor) async {
        refresh()
        guard let activity else { return }
        guard let note else {
            await end()
            return
        }
        let state = NoteActivityAttributes.ContentState(noteID: note.id, text: note.text, color: color)
        guard activity.content.state != state else { return }
        await activity.update(content(for: note, color: color, attributes: activity.attributes))
    }

    private func content(
        for note: Note, color: RGBColor, attributes: NoteActivityAttributes
    ) -> ActivityContent<NoteActivityAttributes.ContentState> {
        ActivityContent(
            state: .init(noteID: note.id, text: note.text, color: color),
            staleDate: attributes.expiresAt
        )
    }

    private func endAll() async {
        for activity in NoteActivity.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private func observeActivityUpdates() async {
        for await activity in NoteActivity.activityUpdates {
            refresh()
            observeState(of: activity)
        }
    }

    private func observeState(of activity: NoteActivity) {
        Task { [weak self] in
            for await _ in activity.activityStateUpdates {
                self?.refresh()
            }
        }
    }
}
