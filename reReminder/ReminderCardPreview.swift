import SwiftUI

/// La tarjeta en vivo tal como se verá en la pantalla bloqueada.
struct ReminderCardPreview: View {
    let text: String
    let color: RGBColor

    var body: some View {
        ReminderCard(text: text, color: color) {
            CloseCircle(color: color)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(color.color, in: .rect(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(color.border, lineWidth: 2))
    }
}
