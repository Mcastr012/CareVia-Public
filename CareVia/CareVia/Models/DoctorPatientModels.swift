import Foundation
import FirebaseFirestore

struct DoctorProfile: Identifiable, Hashable, Codable {
    let id: String
    var fullName: String
    var clinicName: String
    var specialty: CareSpecialty
    var plan: CarePlan
    var avatarBase64: String?
    var clinicDescription: String
    var clinicPhone: String
    var clinicAddress: String

    var firestoreData: [String: Any] {
        var payload: [String: Any] = [
            "fullName": fullName,
            "clinicName": clinicName,
            "specialty": specialty.rawValue,
            "plan": plan.rawValue,
            "clinicDescription": clinicDescription,
            "clinicPhone": clinicPhone,
            "clinicAddress": clinicAddress
        ]

        if let avatarBase64, !avatarBase64.isEmpty {
            payload["avatarBase64"] = avatarBase64
        }

        return payload
    }

    init(
        id: String,
        fullName: String,
        clinicName: String,
        specialty: CareSpecialty,
        plan: CarePlan,
        avatarBase64: String? = nil,
        clinicDescription: String = "",
        clinicPhone: String = "",
        clinicAddress: String = ""
    ) {
        self.id = id
        self.fullName = fullName
        self.clinicName = clinicName
        self.specialty = specialty
        self.plan = plan
        self.avatarBase64 = avatarBase64
        self.clinicDescription = clinicDescription
        self.clinicPhone = clinicPhone
        self.clinicAddress = clinicAddress
    }

    init?(id: String, data: [String: Any]) {
        let fallbackName = "Doctor"
        let fallbackClinic = "CareVia Clinic"
        let rawName = (data["fullName"] as? String) ?? fallbackName
        let rawClinic = (data["clinicName"] as? String) ?? fallbackClinic
        let specialtyRaw = (data["specialty"] as? String) ?? CareSpecialty.generalPractice.rawValue
        let planRaw = (data["plan"] as? String) ?? CarePlan.basic.rawValue

        self.id = id
        self.fullName = rawName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackName : rawName
        self.clinicName = rawClinic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackClinic : rawClinic
        self.specialty = CareSpecialty(rawValue: specialtyRaw) ?? .generalPractice
        self.plan = CarePlan(rawValue: planRaw) ?? .basic
        self.avatarBase64 = data["avatarBase64"] as? String
        self.clinicDescription = (data["clinicDescription"] as? String) ?? ""
        self.clinicPhone = (data["clinicPhone"] as? String) ?? ""
        self.clinicAddress = (data["clinicAddress"] as? String) ?? ""
    }
}

struct PatientRecord: Identifiable, Hashable, Codable {
    let id: String
    let doctorId: String
    var name: String
    var email: String
    var phone: String
    var birthdate: Date?
    var notes: String
    var lastVisit: Date?
    var balance: Double
    var createdAt: Date
    var photoBase64: String?

    var firestoreData: [String: Any] {
        var payload: [String: Any] = [
            "doctorId": doctorId,
            "name": name,
            "email": email,
            "phone": phone,
            "notes": notes,
            "balance": balance,
            "createdAt": Timestamp(date: createdAt)
        ]

        if let birthdate {
            payload["birthdate"] = Timestamp(date: birthdate)
        }

        if let lastVisit {
            payload["lastVisit"] = Timestamp(date: lastVisit)
        }

        if let photoBase64, !photoBase64.isEmpty {
            payload["photoBase64"] = photoBase64
        }

        return payload
    }

    init(
        id: String = UUID().uuidString,
        doctorId: String,
        name: String,
        email: String = "",
        phone: String,
        birthdate: Date? = nil,
        notes: String,
        lastVisit: Date? = nil,
        balance: Double = 0,
        createdAt: Date = .now,
        photoBase64: String? = nil
    ) {
        self.id = id
        self.doctorId = doctorId
        self.name = name
        self.email = email
        self.phone = phone
        self.birthdate = birthdate
        self.notes = notes
        self.lastVisit = lastVisit
        self.balance = balance
        self.createdAt = createdAt
        self.photoBase64 = photoBase64
    }

    init?(id: String, data: [String: Any]) {
        guard
            let doctorId = data["doctorId"] as? String,
            let name = data["name"] as? String,
            let phone = data["phone"] as? String,
            let notes = data["notes"] as? String,
            let balance = data["balance"] as? Double,
            let createdAtTS = data["createdAt"] as? Timestamp
        else {
            return nil
        }

        self.id = id
        self.doctorId = doctorId
        self.name = name
        self.email = (data["email"] as? String) ?? ""
        self.phone = phone
        self.notes = notes
        self.balance = balance
        self.createdAt = createdAtTS.dateValue()
        self.birthdate = (data["birthdate"] as? Timestamp)?.dateValue()
        self.lastVisit = (data["lastVisit"] as? Timestamp)?.dateValue()
        self.photoBase64 = data["photoBase64"] as? String
    }
}

