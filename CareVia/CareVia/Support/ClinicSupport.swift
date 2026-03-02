import Foundation
import UserNotifications

final class ClinicLocalStore {
    private let folderName = "CareViaCache"

    func save(snapshot: ClinicSnapshot, for doctorId: String) {
        guard let url = snapshotURL(for: doctorId) else { return }
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: url, options: .atomic)
        } catch {
            // Cache is best-effort.
        }
    }

    func load(for doctorId: String) -> ClinicSnapshot? {
        guard let url = snapshotURL(for: doctorId) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(ClinicSnapshot.self, from: data)
        } catch {
            return nil
        }
    }

    private func snapshotURL(for doctorId: String) -> URL? {
        guard let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folderURL = baseURL.appendingPathComponent(folderName, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        } catch {
            return nil
        }
        return folderURL.appendingPathComponent("snapshot-\(doctorId).json")
    }
}

final class AppointmentReminderManager {
    private let center = UNUserNotificationCenter.current()
    private let identifierPrefix = "carevia.reminder."

    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        @unknown default:
            return false
        }
    }

    func isAuthorized() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    func scheduleReminders(for appointments: [AppointmentRecord]) async {
        await clearExistingReminders()
        for appointment in appointments {
            await schedule(for: appointment, offset: 60 * 60, suffix: "1h")
            await schedule(for: appointment, offset: 60 * 60 * 24, suffix: "24h")
        }
    }

    private func clearExistingReminders() async {
        let identifiers = await pendingRequestIdentifiers()
        let careviaIDs = identifiers.filter { $0.hasPrefix(identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: careviaIDs)
    }

    private func pendingRequestIdentifiers() async -> [String] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[String], Never>) in
            center.getPendingNotificationRequests { requests in
                continuation.resume(returning: requests.map(\.identifier))
            }
        }
    }

    private func schedule(for appointment: AppointmentRecord, offset: TimeInterval, suffix: String) async {
        let fireDate = appointment.date.addingTimeInterval(-offset)
        guard fireDate > Date().addingTimeInterval(30) else { return }

        let content = UNMutableNotificationContent()
        content.title = "CareVia Reminder"
        content.body = "Appointment with \(appointment.patientName) at \(appointment.date.formatted(date: .omitted, time: .shortened))."
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: "\(identifierPrefix)\(appointment.id).\(suffix)",
            content: content,
            trigger: trigger
        )

        _ = try? await addRequest(request)
    }

    private func addRequest(_ request: UNNotificationRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            center.add(request) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }
}
