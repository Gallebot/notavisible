import SwiftUI

/// Lista los pendientes de la app Recordatorios para convertirlos en notas.
struct ReminderImportView: View {
    @Environment(NoteStore.self) private var store
    @Environment(RemindersService.self) private var reminders
    @Environment(\.dismiss) private var dismiss
    @State private var items: [ReminderItem]?
    @State private var query = ""

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Recordatorios")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: $query, prompt: "Buscar")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Listo") { dismiss() }
                    }
                }
                .task { items = await reminders.incompleteReminders() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let items {
            if !reminders.hasAccess {
                ContentUnavailableView {
                    Label("Sin acceso a Recordatorios", systemImage: "checklist")
                } description: {
                    Text("Permite el acceso en Ajustes > Apps > reReminder > Recordatorios.")
                } actions: {
                    Button("Abrir Ajustes") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            } else if items.isEmpty {
                ContentUnavailableView("Sin pendientes", systemImage: "checkmark.circle", description: Text("No hay recordatorios sin completar."))
            } else {
                List(filtered(items)) { item in
                    Button {
                        store.add(item.title, reminderID: item.id)
                    } label: {
                        row(for: item)
                    }
                    .tint(.primary)
                    .disabled(store.note(reminderID: item.id) != nil)
                }
            }
        } else {
            ProgressView()
        }
    }

    private func filtered(_ items: [ReminderItem]) -> [ReminderItem] {
        let query = query.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? items : items.filter { $0.title.localizedStandardContains(query) }
    }

    private func row(for item: ReminderItem) -> some View {
        let imported = store.note(reminderID: item.id) != nil
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).lineLimit(2)
                HStack(spacing: 4) {
                    Text(item.listName)
                    if let due = item.dueDate {
                        Text("· \(due, format: .dateTime.day().month().hour().minute())")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: imported ? "checkmark.circle.fill" : "plus.circle")
                .foregroundStyle(imported ? AnyShapeStyle(.green) : AnyShapeStyle(.tint))
        }
    }
}
