import EventKit
import Foundation
import Observation

struct ReminderItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let dueDate: Date?
    let listName: String
}

/// Integración con la app Recordatorios: importar pendientes y guardar notas como recordatorios.
@MainActor @Observable
final class RemindersService {
    private(set) var hasAccess = false
    var errorMessage: String?

    @ObservationIgnored private let store = EKEventStore()

    init() {
        refreshStatus()
    }

    func refreshStatus() {
        hasAccess = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    }

    func requestAccess() async -> Bool {
        errorMessage = nil
        refreshStatus()
        guard !hasAccess else { return true }
        hasAccess = (try? await store.requestFullAccessToReminders()) ?? false
        if !hasAccess {
            errorMessage = "Permite el acceso a Recordatorios en Ajustes > Apps > reReminder."
        }
        return hasAccess
    }

    func incompleteReminders() async -> [ReminderItem] {
        guard await requestAccess() else { return [] }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        let items: [ReminderItem] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let items = (reminders ?? []).map { reminder in
                    ReminderItem(
                        id: reminder.calendarItemIdentifier,
                        title: reminder.title ?? "",
                        dueDate: reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) },
                        listName: reminder.calendar?.title ?? ""
                    )
                }
                continuation.resume(returning: items)
            }
        }
        return items
            .filter { !$0.title.isEmpty }
            .sorted { ($0.dueDate ?? .distantFuture, $0.title) < ($1.dueDate ?? .distantFuture, $1.title) }
    }

    /// Crea o actualiza el recordatorio vinculado a la nota. Devuelve su identificador.
    func save(_ note: Note, dueDate: Date?) async -> String? {
        guard await requestAccess() else { return nil }
        let reminder: EKReminder
        if let id = note.reminderID, let existing = store.calendarItem(withIdentifier: id) as? EKReminder {
            reminder = existing
        } else {
            guard let list = store.defaultCalendarForNewReminders() else {
                errorMessage = "No hay una lista predeterminada en Recordatorios."
                return nil
            }
            reminder = EKReminder(eventStore: store)
            reminder.calendar = list
        }
        reminder.title = note.text
        if let dueDate {
            reminder.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: dueDate
            )
            reminder.alarms = [EKAlarm(absoluteDate: dueDate)]
        }
        do {
            try store.save(reminder, commit: true)
            return reminder.calendarItemIdentifier
        } catch {
            errorMessage = "No se pudo guardar en Recordatorios: \(error.localizedDescription)"
            return nil
        }
    }

    /// Marca o reabre el recordatorio vinculado a la nota.
    func setCompleted(_ completed: Bool, for note: Note) async {
        guard let id = note.reminderID, await requestAccess(),
              let reminder = store.calendarItem(withIdentifier: id) as? EKReminder,
              reminder.isCompleted != completed
        else { return }
        reminder.isCompleted = completed
        do {
            try store.save(reminder, commit: true)
        } catch {
            errorMessage = "No se pudo actualizar en Recordatorios: \(error.localizedDescription)"
        }
    }

    /// Estado de completado de los recordatorios indicados. Omite los que ya no existen.
    func completionStates(for ids: [String]) -> [String: Bool] {
        guard hasAccess else { return [:] }
        var states: [String: Bool] = [:]
        for id in ids {
            if let reminder = store.calendarItem(withIdentifier: id) as? EKReminder {
                states[id] = reminder.isCompleted
            }
        }
        return states
    }

    /// Al editar una nota vinculada, actualiza el título del recordatorio.
    func updateTitleIfLinked(_ note: Note) {
        guard hasAccess, let id = note.reminderID,
              let reminder = store.calendarItem(withIdentifier: id) as? EKReminder,
              reminder.title != note.text
        else { return }
        reminder.title = note.text
        try? store.save(reminder, commit: true)
    }
}
