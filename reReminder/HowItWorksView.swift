import SwiftUI

/// Presentación de los tres modos de reReminder.
struct HowItWorksView: View {
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            TabView {
                IntroPage(title: "En vivo", tint: .red, rows: [
                    IntroRow(icon: "text.bubble", text: "Muestra el texto con la función de Actividades en Vivo."),
                    IntroRow(icon: "12.square", text: "Cada activación dura hasta 12 horas."),
                    IntroRow(icon: "scissors", text: "El texto que se puede mostrar tiene un límite de \(Note.maxLength) caracteres."),
                ])

                IntroPage(title: "Único", rows: [
                    IntroRow(icon: "square.stack", text: "Muestra el texto como una notificación normal."),
                    IntroRow(icon: "photo.on.rectangle", text: "Adjunta una foto y mírala manteniendo pulsada la notificación."),
                    IntroRow(icon: "30.square", text: "Puedes acumular hasta \(NotificationManager.singleLimit)."),
                    IntroRow(icon: "exclamationmark.circle", text: "El sistema puede eliminarlas automáticamente después de una semana."),
                ])

                IntroPage(title: "Infinito", rows: [
                    IntroRow(icon: "repeat.1", text: "Una notificación que se repite cada cierto tiempo."),
                    IntroRow(icon: "\(NotificationManager.endlessLimit).circle", text: "Puedes registrar hasta \(NotificationManager.endlessLimit) Infinitos."),
                ]) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("* Si recibes Infinitos no deseados, toca el botón de abajo para detenerlos.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button("Forzar cierre de todos los Infinitos") {
                            Task { await notifications.forceCloseAllEndless() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.primary)
                        .foregroundStyle(Color(.systemBackground))
                    }
                    .padding(.top, 8)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(.fill.tertiary, in: Circle())
            }
            .padding()
            .accessibilityLabel("Cerrar")
        }
    }
}

private struct IntroRow: Identifiable {
    let icon: String
    let text: String
    var id: String { text }
}

private struct IntroPage<Footer: View>: View {
    let title: String
    var tint: Color = .primary
    let rows: [IntroRow]
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer()
            Text(title)
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(tint)
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 18) {
                    Image(systemName: row.icon)
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                        .frame(width: 44)
                    Text(row.text)
                        .font(.title3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            footer()
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 32)
        .padding(.bottom, 40)
    }
}

extension IntroPage where Footer == EmptyView {
    init(title: String, tint: Color = .primary, rows: [IntroRow]) {
        self.init(title: title, tint: tint, rows: rows) { EmptyView() }
    }
}
