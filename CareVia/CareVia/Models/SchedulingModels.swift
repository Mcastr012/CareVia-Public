import Foundation
import FirebaseFirestore

struct AppointmentRecord: Identifiable, Hashable, Codable {
    let id: String
    let doctorId: String
    let patientId: String
    var patientName: String
    var date: Date
    var status: AppointmentStatus
    var reason: String

    var firestoreData: [String: Any] {
        [
            "doctorId": doctorId,
            "patientId": patientId,
            "patientName": patientName,
            "date": Timestamp(date: date),
            "status": status.rawValue,
            "reason": reason
        ]
    }

    init(
        id: String = UUID().uuidString,
        doctorId: String,
        patientId: String,
        patientName: String,
        date: Date,
        status: AppointmentStatus = .scheduled,
        reason: String
    ) {
        self.id = id
        self.doctorId = doctorId
        self.patientId = patientId
        self.patientName = patientName
        self.date = date
        self.status = status
        self.reason = reason
    }

    init?(id: String, data: [String: Any]) {
        guard
            let doctorId = data["doctorId"] as? String,
            let patientId = data["patientId"] as? String,
            let patientName = data["patientName"] as? String,
            let dateTS = data["date"] as? Timestamp,
            let statusRaw = data["status"] as? String,
            let status = AppointmentStatus(rawValue: statusRaw),
            let reason = data["reason"] as? String
        else {
            return nil
        }

        self.id = id
        self.doctorId = doctorId
        self.patientId = patientId
        self.patientName = patientName
        self.date = dateTS.dateValue()
        self.status = status
        self.reason = reason
    }
}

struct PaymentRecord: Identifiable, Hashable, Codable {
    let id: String
    let doctorId: String
    let patientId: String
    var patientName: String
    var amount: Double
    var date: Date
    var status: PaymentStatus

    var firestoreData: [String: Any] {
        [
            "doctorId": doctorId,
            "patientId": patientId,
            "patientName": patientName,
            "amount": amount,
            "date": Timestamp(date: date),
            "status": status.rawValue
        ]
    }

    init(
        id: String = UUID().uuidString,
        doctorId: String,
        patientId: String,
        patientName: String,
        amount: Double,
        date: Date = .now,
        status: PaymentStatus
    ) {
        self.id = id
        self.doctorId = doctorId
        self.patientId = patientId
        self.patientName = patientName
        self.amount = amount
        self.date = date
        self.status = status
    }

    init?(id: String, data: [String: Any]) {
        guard
            let doctorId = data["doctorId"] as? String,
            let patientId = data["patientId"] as? String,
            let patientName = data["patientName"] as? String,
            let amount = data["amount"] as? Double,
            let dateTS = data["date"] as? Timestamp,
            let statusRaw = data["status"] as? String,
            let status = PaymentStatus(rawValue: statusRaw)
        else {
            return nil
        }

        self.id = id
        self.doctorId = doctorId
        self.patientId = patientId
        self.patientName = patientName
        self.amount = amount
        self.date = dateTS.dateValue()
        self.status = status
    }
}

