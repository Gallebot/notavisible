import Foundation
import Observation

@MainActor @Observable
final class AppSettings {
    private static let colorKey = "liveColor"
    private static let introKey = "didShowIntro"

    /// Color de fondo de la tarjeta en vivo.
    var liveColor: RGBColor {
        didSet {
            if let data = try? JSONEncoder().encode(liveColor) {
                UserDefaults.standard.set(data, forKey: Self.colorKey)
            }
        }
    }

    var didShowIntro: Bool {
        didSet { UserDefaults.standard.set(didShowIntro, forKey: Self.introKey) }
    }

    init() {
        liveColor = UserDefaults.standard.data(forKey: Self.colorKey)
            .flatMap { try? JSONDecoder().decode(RGBColor.self, from: $0) } ?? .meteorRed
        didShowIntro = UserDefaults.standard.bool(forKey: Self.introKey)
    }
}
