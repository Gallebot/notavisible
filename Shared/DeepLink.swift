import Foundation

/// Enlaces `rereminder://nota/<uuid>` usados por la Actividad en Vivo y los widgets.
enum DeepLink {
    static let scheme = "rereminder"
    static let home = URL(string: "\(scheme)://inicio")!

    static func url(for noteID: UUID) -> URL {
        URL(string: "\(scheme)://nota/\(noteID.uuidString)")!
    }

    static func noteID(from url: URL) -> UUID? {
        guard url.scheme == scheme, url.host() == "nota" else { return nil }
        return UUID(uuidString: url.lastPathComponent)
    }
}
