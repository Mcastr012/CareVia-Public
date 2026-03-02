import Foundation

struct StoredPatientAccount: Codable {
    let id: String
    let fullName: String
    let email: String
    let password: String
    let createdAt: Date
}

struct PatientDoctorConnection: Identifiable, Hashable, Codable {
    let id: String
    let doctorId: String
    let clinicName: String
    let accessCode: String
    let consultationSummary: String
    let expiresAt: Date
    let connectedAt: Date
}

final class PatientAccountStore {
    private enum Keys {
        static let account = "carevia.patient.account"
        static let activeSession = "carevia.patient.account.active"
        static let doctorConnections = "carevia.patient.account.doctorConnections"
    }

    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    func saveAccount(_ account: StoredPatientAccount) {
        guard let data = try? encoder.encode(account) else { return }
        defaults.set(data, forKey: Keys.account)
    }

    func loadAccount() -> StoredPatientAccount? {
        guard let data = defaults.data(forKey: Keys.account) else { return nil }
        return try? decoder.decode(StoredPatientAccount.self, from: data)
    }

    func saveActiveSession(_ isActive: Bool) {
        defaults.set(isActive, forKey: Keys.activeSession)
    }

    func loadActiveSession() -> Bool {
        defaults.bool(forKey: Keys.activeSession)
    }

    func saveDoctorConnections(_ connections: [PatientDoctorConnection]) {
        guard let data = try? encoder.encode(connections) else { return }
        defaults.set(data, forKey: Keys.doctorConnections)
    }

    func loadDoctorConnections() -> [PatientDoctorConnection] {
        guard let data = defaults.data(forKey: Keys.doctorConnections) else { return [] }
        return (try? decoder.decode([PatientDoctorConnection].self, from: data)) ?? []
    }
}
