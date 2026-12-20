import Foundation
import Observation
import UserNotifications

/// Un Infinito activo: una notificación que se repite cada cierto intervalo.
struct EndlessReminder: Identifiable, Hashable {
    let id: String
    let noteID: UUID?
    let text: String
    let interval: TimeInterval
}

/// Modos «Único» (notificación normal) e «Infinito» (notificación que se repite).
@MainActor @Observable
final class NotificationManager: NSObject {
    static let singleLimit = 30
    static let endlessLimit = 5
    static let endlessIntervals: [TimeInterval] = [60, 300, 600, 900, 1800, 3600, 7200, 14400]

    private static let singlePrefix = "unico."
    private static let endlessPrefix = "infinito."
    private static let immediateSuffix = ".ahora"

    private(set) var endless: [EndlessReminder] = []
    var errorMessage: String?
    /// Nota que el usuario abrió tocando una notificación.
    var openedNoteID: UUID?

    @ObservationIgnored private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    static func label(for interval: TimeInterval) -> String {
        let minutes = Int(interval / 60)
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h"
    }

    // MARK: Único

    func sendSingle(_ note: Note, imageURL: URL?) async {
        guard await ensureAuthorized() else { return }
        await trimSingles()
        let request = UNNotificationRequest(
            identifier: Self.singlePrefix + UUID().uuidString,
            content: makeContent(for: note, imageURL: imageURL, thread: "unico"),
            trigger: nil
        )
        await add(request)
    }

    /// Mantiene como máximo 30 notificaciones Únicas en el Centro de notificaciones.
    private func trimSingles() async {
        let singles = await center.deliveredNotifications()
            .filter { $0.request.identifier.hasPrefix(Self.singlePrefix) }
            .sorted { $0.date < $1.date }
        let excess = singles.count - (Self.singleLimit - 1)
        guard excess > 0 else { return }
        center.removeDeliveredNotifications(withIdentifiers: singles.prefix(excess).map(\.request.identifier))
    }

    // MARK: Infinito

    func startEndless(_ note: Note, imageURL: URL?, every interval: TimeInterval) async {
        guard await ensureAuthorized() else { return }
        await refreshEndless()
        guard endless.count < Self.endlessLimit else {
            errorMessage = "Puedes registrar hasta \(Self.endlessLimit) Infinitos."
            return
        }
        let id = Self.endlessPrefix + UUID().uuidString
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, interval), repeats: true)
        await add(UNNotificationRequest(
            identifier: id,
            content: makeContent(for: note, imageURL: imageURL, thread: "infinito"),
            trigger: trigger
        ))
        // La primera aparece de inmediato; las siguientes, en cada intervalo.
        await add(UNNotificationRequest(
            identifier: id + Self.immediateSuffix,
            content: makeContent(for: note, imageURL: imageURL, thread: "infinito"),
            trigger: nil
        ))
        await refreshEndless()
    }

    func stopEndless(_ id: String) async {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id, id + Self.immediateSuffix])
        await refreshEndless()
    }

    func stopEndless(forNote noteID: UUID) async {
        for item in endless where item.noteID == noteID {
            await stopEndless(item.id)
        }
    }

    /// Detiene todos los Infinitos, incluidos los que la app ya no tenga registrados.
    func forceCloseAllEndless() async {
        let pending = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.endlessPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        let delivered = await center.deliveredNotifications()
            .map(\.request.identifier)
            .filter { $0.hasPrefix(Self.endlessPrefix) }
        center.removeDeliveredNotifications(withIdentifiers: delivered)
        await refreshEndless()
    }

    /// Los Infinitos activos son las solicitudes repetitivas pendientes.
    func refreshEndless() async {
        endless = await center.pendingNotificationRequests().compactMap { request in
            guard request.identifier.hasPrefix(Self.endlessPrefix),
                  let trigger = request.trigger as? UNTimeIntervalNotificationTrigger
            else { return nil }
            return EndlessReminder(
                id: request.identifier,
                noteID: (request.content.userInfo["noteID"] as? String).flatMap(UUID.init),
                text: request.content.body,
                interval: trigger.timeInterval
            )
        }
        .sorted { $0.id < $1.id }
    }

    // MARK: Común

    private func ensureAuthorized() async -> Bool {
        errorMessage = nil
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if !granted { errorMessage = "Sin permiso, reReminder no puede enviar notificaciones." }
            return granted
        default:
            errorMessage = "Activa las notificaciones de reReminder en Ajustes."
            return false
        }
    }

    private func add(_ request: UNNotificationRequest) async {
        do {
            try await center.add(request)
        } catch {
            errorMessage = "No se pudo programar la notificación: \(error.localizedDescription)"
        }
    }

    private func makeContent(for note: Note, imageURL: URL?, thread: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.body = note.text
        content.sound = .default
        content.threadIdentifier = thread
        content.userInfo = ["noteID": note.id.uuidString]
        if let imageURL, let attachment = Self.attachment(copying: imageURL) {
            content.attachments = [attachment]
        }
        return content
    }

    /// El sistema mueve el archivo adjunto, así que se adjunta una copia.
    private static func attachment(copying url: URL) -> UNNotificationAttachment? {
        let copy = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).jpg")
        do {
            try FileManager.default.copyItem(at: url, to: copy)
            return try UNNotificationAttachment(identifier: "foto", url: copy)
        } catch {
            return nil
        }
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    /// Muestra las notificaciones también con la app abierta.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let noteID = (response.notification.request.content.userInfo["noteID"] as? String).flatMap(UUID.init)
        await MainActor.run { self.openedNoteID = noteID }
    }
}
