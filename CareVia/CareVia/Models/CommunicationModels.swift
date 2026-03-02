import Foundation
import FirebaseFirestore

struct PatientAccessGrant: Identifiable, Hashable, Codable {
    let id: String
    let doctorId: String
    let patientId: String
    var patientName: String
    var accessCode: String
    var createdAt: Date
    var expiresAt: Date
    var status: AccessStatus
    var consultationSummary: String

    var isCurrentlyActive: Bool {
        status == .active && expiresAt > .now
    }

    var shareLink: String {
        "https://carevia.app/access?code=\(accessCode)&grant=\(id)"
    }

    var firestoreData: [String: Any] {
        [
            "doctorId": doctorId,
            "patientId": patientId,
            "patientName": patientName,
            "accessCode": accessCode,
            "createdAt": Timestamp(date: createdAt),
            "expiresAt": Timestamp(date: expiresAt),
            "status": status.rawValue,
            "consultationSummary": consultationSummary
        ]
    }

    init(
        id: String = UUID().uuidString,
        doctorId: String,
        patientId: String,
        patientName: String,
        accessCode: String,
        createdAt: Date = .now,
        expiresAt: Date,
        status: AccessStatus = .active,
        consultationSummary: String
    ) {
        self.id = id
        self.doctorId = doctorId
        self.patientId = patientId
        self.patientName = patientName
        self.accessCode = accessCode
        self.createdAt = createdAt
        self.expiresAt = expiresAt
        self.status = status
        self.consultationSummary = consultationSummary
    }

    init?(id: String, data: [String: Any]) {
        guard
            let doctorId = data["doctorId"] as? String,
            let patientId = data["patientId"] as? String,
            let patientName = data["patientName"] as? String,
            let accessCode = data["accessCode"] as? String,
            let createdAtTS = data["createdAt"] as? Timestamp,
            let expiresAtTS = data["expiresAt"] as? Timestamp,
            let statusRaw = data["status"] as? String,
            let status = AccessStatus(rawValue: statusRaw),
            let consultationSummary = data["consultationSummary"] as? String
        else {
            return nil
        }

        self.id = id
        self.doctorId = doctorId
        self.patientId = patientId
        self.patientName = patientName
        self.accessCode = accessCode
        self.createdAt = createdAtTS.dateValue()
        self.expiresAt = expiresAtTS.dateValue()
        self.status = status
        self.consultationSummary = consultationSummary
    }
}

struct ClinicMessage: Identifiable, Hashable, Codable {
    let id: String
    let doctorId: String
    let grantId: String
    var senderRole: MessageSenderRole
    var senderLabel: String
    var text: String
    var imageBase64: String?
    var createdAt: Date

    var firestoreData: [String: Any] {
        var payload: [String: Any] = [
            "doctorId": doctorId,
            "grantId": grantId,
            "senderRole": senderRole.rawValue,
            "senderLabel": senderLabel,
            "text": text,
            "createdAt": Timestamp(date: createdAt)
        ]

        if let imageBase64, !imageBase64.isEmpty {
            payload["imageBase64"] = imageBase64
        }

        return payload
    }

    init(
        id: String = UUID().uuidString,
        doctorId: String,
        grantId: String,
        senderRole: MessageSenderRole,
        senderLabel: String,
        text: String,
        imageBase64: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.doctorId = doctorId
        self.grantId = grantId
        self.senderRole = senderRole
        self.senderLabel = senderLabel
        self.text = text
        self.imageBase64 = imageBase64
        self.createdAt = createdAt
    }

    init?(id: String, data: [String: Any]) {
        guard
            let doctorId = data["doctorId"] as? String,
            let grantId = data["grantId"] as? String,
            let senderRoleRaw = data["senderRole"] as? String,
            let senderRole = MessageSenderRole(rawValue: senderRoleRaw),
            let senderLabel = data["senderLabel"] as? String,
            let text = data["text"] as? String,
            let createdAtTS = data["createdAt"] as? Timestamp
        else {
            return nil
        }

        self.id = id
        self.doctorId = doctorId
        self.grantId = grantId
        self.senderRole = senderRole
        self.senderLabel = senderLabel
        self.text = text
        self.imageBase64 = data["imageBase64"] as? String
        self.createdAt = createdAtTS.dateValue()
    }
}

struct ClinicSnapshot: Codable {
    var profile: DoctorProfile
    var patients: [PatientRecord]
    var appointments: [AppointmentRecord]
    var payments: [PaymentRecord]
    var accessGrants: [PatientAccessGrant]
    var messages: [ClinicMessage]
}

struct ClinicNotificationItem: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let message: String
    let date: Date
    let symbol: String
}

extension DoctorProfile {
    static func preview(id: String) -> DoctorProfile {
        .init(
            id: id,
            fullName: "Doctor",
            clinicName: "CareVia Clinic",
            specialty: .generalPractice,
            plan: .basic,
            avatarBase64: nil
        )
    }
}

extension ClinicSnapshot {
    static func preview(doctorId: String, profile: DoctorProfile? = nil) -> ClinicSnapshot {
        .init(
            profile: profile ?? DoctorProfile.preview(id: doctorId),
            patients: [],
            appointments: [],
            payments: [],
            accessGrants: [],
            messages: []
        )
    }
}
