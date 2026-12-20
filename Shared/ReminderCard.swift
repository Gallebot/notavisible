import SwiftUI

/// Tarjeta estilo Meteor: cabecera «📌 reReminder» y el texto grande y centrado.
struct ReminderCard<Accessory: View>: View {
    let text: String
    let color: RGBColor
    var isBlurred = false
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Text("📌")
                Text("reReminder")
                    .fontWeight(.semibold)
                    .opacity(0.85)
                Spacer(minLength: 8)
                accessory()
            }
            .font(.subheadline)

            Text(text)
                .font(.system(size: 34, weight: .bold))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.45)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                // Con la pantalla siempre activa el texto se muestra borroso.
                .blur(radius: isBlurred ? 10 : 0)
        }
        .foregroundStyle(color.foreground)
    }
}

extension ReminderCard where Accessory == EmptyView {
    init(text: String, color: RGBColor, isBlurred: Bool = false) {
        self.init(text: text, color: color, isBlurred: isBlurred) { EmptyView() }
    }
}

/// Botón circular de cierre de la tarjeta.
struct CloseCircle: View {
    let color: RGBColor

    var body: some View {
        Image(systemName: "xmark")
            .font(.system(size: 13, weight: .bold))
            .frame(width: 30, height: 30)
            .background(color.foreground.opacity(0.15), in: Circle())
    }
}
