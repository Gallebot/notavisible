import EventKit
import SwiftUI

@main
struct ReReminderApp: App {
    @State private var settings: AppSettings
    @State private var liveActivity: LiveActivityController
    @State private var store: NoteStore
    @State private var notifications = NotificationManager()
    @State private var reminders = RemindersService()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let settings = AppSettings()
        let liveActivity = LiveActivityController()
        _settings = State(initialValue: settings)
        _liveActivity = State(initialValue: liveActivity)
        _store = State(initialValue: NoteStore(liveActivity: liveActivity, settings: settings))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(settings)
                .environment(store)
                .environment(liveActivity)
                .environment(notifications)
                .environment(reminders)
                .task {
                    for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged) {
                        syncReminderCompletion()
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            store.reconcile()
            reminders.refreshStatus()
            syncReminderCompletion()
            Task { await notifications.refreshEndless() }
        }
    }

    /// Lo completado o reabierto en la app Recordatorios se refleja en las notas vinculadas.
    private func syncReminderCompletion() {
        let ids = store.notes.compactMap(\.reminderID)
        guard !ids.isEmpty else { return }
        store.syncCompletion(with: reminders.completionStates(for: ids))
    }
}
