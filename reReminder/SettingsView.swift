import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(NoteStore.self) private var store
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.dismiss) private var dismiss
    @State private var showsIntro = false

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section {
                    ReminderCardPreview(text: store.selectedNote?.text ?? "Prueba", color: settings.liveColor)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text("Vista previa")
                }

                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ColorPreset.all) { preset in
                            Button {
                                settings.liveColor = preset.color
                            } label: {
                                Circle()
                                    .fill(preset.color.color)
                                    .strokeBorder(preset.color.border, lineWidth: 2)
                                    .frame(width: 44, height: 44)
                                    .overlay {
                                        if preset.color == settings.liveColor {
                                            Image(systemName: "checkmark")
                                                .font(.headline)
                                                .foregroundStyle(preset.color.foreground)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(preset.name)
                        }
                    }
                    .padding(.vertical, 8)

                    ColorPicker(
                        "Personalizado",
                        selection: Binding(
                            get: { settings.liveColor.color },
                            set: { settings.liveColor = RGBColor($0) }
                        ),
                        supportsOpacity: false
                    )
                } header: {
                    Text("Color de fondo")
                } footer: {
                    Text("Se usa en la pantalla bloqueada, la Isla Dinámica y el Apple Watch.")
                }

                Section {
                    Button("Cómo funciona", systemImage: "questionmark.circle") { showsIntro = true }
                }

                Section {
                    Button("Forzar cierre de todos los Infinitos", role: .destructive) {
                        Task { await notifications.forceCloseAllEndless() }
                    }
                } footer: {
                    Text("Detiene todas las notificaciones que se repiten.")
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
            .onChange(of: settings.liveColor) { store.syncLive() }
            .sheet(isPresented: $showsIntro) { HowItWorksView() }
        }
    }
}
