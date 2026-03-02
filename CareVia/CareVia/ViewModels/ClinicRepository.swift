import Foundation
import FirebaseFirestore

protocol ClinicRepository {
    func fetchSnapshot(for doctorId: String) async throws -> ClinicSnapshot
    func upsertProfile(_ profile: DoctorProfile) async throws
    func upsertPatient(_ patient: PatientRecord) async throws
    func upsertAppointment(_ appointment: AppointmentRecord) async throws
    func upsertPayment(_ payment: PaymentRecord) async throws
    func upsertAccessGrant(_ grant: PatientAccessGrant) async throws
    func upsertAccessCodeIndex(for grant: PatientAccessGrant) async throws
    func upsertMessage(_ message: ClinicMessage) async throws
}

final class FirestoreClinicRepository: ClinicRepository {
    private let db = Firestore.firestore()

    private enum Path {
        static let users = "users"
        static let patients = "patients"
        static let appointments = "appointments"
        static let payments = "payments"
        static let accessGrants = "access_grants"
        static let accessCodes = "access_codes"
        static let messages = "messages"
    }

    func fetchSnapshot(for doctorId: String) async throws -> ClinicSnapshot {
        let profile = try await fetchProfile(for: doctorId) ?? DoctorProfile.preview(id: doctorId)

        async let patientsTask = db.collection(Path.patients)
            .whereField("doctorId", isEqualTo: doctorId)
            .getDocuments()

        async let appointmentsTask = db.collection(Path.appointments)
            .whereField("doctorId", isEqualTo: doctorId)
            .getDocuments()

        async let paymentsTask = db.collection(Path.payments)
            .whereField("doctorId", isEqualTo: doctorId)
            .getDocuments()

        async let grantsTask = db.collection(Path.accessGrants)
            .whereField("doctorId", isEqualTo: doctorId)
            .getDocuments()

        async let messagesTask = db.collection(Path.messages)
            .whereField("doctorId", isEqualTo: doctorId)
            .order(by: "createdAt", descending: false)
            .getDocuments()

        let patientDocs = try await patientsTask
        let appointmentDocs = try await appointmentsTask
        let paymentDocs = try await paymentsTask
        let grantDocs = try await grantsTask
        let messageDocs = try await messagesTask

        return ClinicSnapshot(
            profile: profile,
            patients: patientDocs.documents.compactMap { PatientRecord(id: $0.documentID, data: $0.data()) },
            appointments: appointmentDocs.documents.compactMap { AppointmentRecord(id: $0.documentID, data: $0.data()) },
            payments: paymentDocs.documents.compactMap { PaymentRecord(id: $0.documentID, data: $0.data()) },
            accessGrants: grantDocs.documents.compactMap { PatientAccessGrant(id: $0.documentID, data: $0.data()) },
            messages: messageDocs.documents.compactMap { ClinicMessage(id: $0.documentID, data: $0.data()) }
        )
    }

    func upsertProfile(_ profile: DoctorProfile) async throws {
        try await db.collection(Path.users).document(profile.id).setData(profile.firestoreData, merge: true)
    }

    func upsertPatient(_ patient: PatientRecord) async throws {
        try await db.collection(Path.patients).document(patient.id).setData(patient.firestoreData, merge: true)
    }

    func upsertAppointment(_ appointment: AppointmentRecord) async throws {
        try await db.collection(Path.appointments).document(appointment.id).setData(appointment.firestoreData, merge: true)
    }

    func upsertPayment(_ payment: PaymentRecord) async throws {
        try await db.collection(Path.payments).document(payment.id).setData(payment.firestoreData, merge: true)
    }

    func upsertAccessGrant(_ grant: PatientAccessGrant) async throws {
        try await db.collection(Path.accessGrants).document(grant.id).setData(grant.firestoreData, merge: true)
    }

    func upsertAccessCodeIndex(for grant: PatientAccessGrant) async throws {
        let payload: [String: Any] = [
            "grantId": grant.id,
            "doctorId": grant.doctorId,
            "patientId": grant.patientId,
            "patientName": grant.patientName,
            "accessCode": grant.accessCode,
            "status": grant.status.rawValue,
            "expiresAt": Timestamp(date: grant.expiresAt),
            "updatedAt": Timestamp(date: .now)
        ]
        try await db.collection(Path.accessCodes).document(grant.accessCode).setData(payload, merge: true)
    }

    func upsertMessage(_ message: ClinicMessage) async throws {
        try await db.collection(Path.messages).document(message.id).setData(message.firestoreData, merge: true)
    }

    private func fetchProfile(for doctorId: String) async throws -> DoctorProfile? {
        let snapshot = try await db.collection(Path.users).document(doctorId).getDocument()
        guard let data = snapshot.data() else { return nil }
        return DoctorProfile(id: doctorId, data: data)
    }
}

