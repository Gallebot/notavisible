import SwiftUI
import UIKit

/// Color de fondo elegido por el usuario. Viaja en el estado de la Actividad en Vivo.
struct RGBColor: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double

    static let meteorRed = RGBColor(red: 0.47, green: 0.03, blue: 0.03)

    var color: Color { Color(red: red, green: green, blue: blue) }

    /// Contorno más brillante (o más oscuro, si el fondo es claro), como en la tarjeta de referencia.
    var border: Color {
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        UIColor(red: red, green: green, blue: blue, alpha: 1)
            .getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        let adjusted = isLight ? brightness * 0.8 : min(1, brightness * 1.5 + 0.15)
        return Color(hue: hue, saturation: saturation, brightness: adjusted)
    }

    /// Texto blanco sobre fondos oscuros y negro sobre fondos claros.
    var foreground: Color { isLight ? .black : .white }

    var isLight: Bool { 0.2126 * red + 0.7152 * green + 0.0722 * blue > 0.6 }
}

extension RGBColor {
    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        // Los colores de gama amplia pueden salirse de 0…1.
        func clamp(_ value: CGFloat) -> Double { Double(min(max(value, 0), 1)) }
        self.init(red: clamp(r), green: clamp(g), blue: clamp(b))
    }
}

struct ColorPreset: Identifiable {
    let name: String
    let color: RGBColor
    var id: String { name }

    static let all = [
        ColorPreset(name: "Rojo", color: .meteorRed),
        ColorPreset(name: "Naranja", color: RGBColor(red: 0.70, green: 0.28, blue: 0.00)),
        ColorPreset(name: "Amarillo", color: RGBColor(red: 0.96, green: 0.78, blue: 0.20)),
        ColorPreset(name: "Verde", color: RGBColor(red: 0.05, green: 0.36, blue: 0.18)),
        ColorPreset(name: "Azul", color: RGBColor(red: 0.04, green: 0.24, blue: 0.57)),
        ColorPreset(name: "Morado", color: RGBColor(red: 0.29, green: 0.11, blue: 0.48)),
        ColorPreset(name: "Rosa", color: RGBColor(red: 0.62, green: 0.12, blue: 0.35)),
        ColorPreset(name: "Grafito", color: RGBColor(red: 0.17, green: 0.17, blue: 0.18)),
    ]
}
