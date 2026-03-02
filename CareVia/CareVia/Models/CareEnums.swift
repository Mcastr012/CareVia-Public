import Foundation

enum CarePlan: String, CaseIterable, Identifiable, Codable {
    case basic
    case pro
    case clinic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .basic:
            return "Starter"
        case .pro:
            return "Growth"
        case .clinic:
            return "Scale"
        }
    }

    var subtitle: String {
        switch self {
        case .basic:
            return "For solo doctors"
        case .pro:
            return "For growing practices"
        case .clinic:
            return "For high-volume clinics"
        }
    }

    var monthlyPriceUSD: Int {
        switch self {
        case .basic:
            return 20
        case .pro:
            return 60
        case .clinic:
            return 100
        }
    }

    var activeConversationLimit: Int {
        switch self {
        case .basic:
            return 10
        case .pro:
            return 30
        case .clinic:
            return 100
        }
    }

    var freeTrialMonths: Int { 2 }

    var freeTrialDescription: String {
        "\(freeTrialMonths)-month free trial"
    }

    var supportsMultiClinic: Bool {
        self == .clinic
    }

    var limitDescription: String {
        "\(activeConversationLimit) active conversations"
    }
}

enum CareSpecialty: String, CaseIterable, Identifiable, Codable {
    case allergyImmunology
    case anesthesiology
    case cardiology
    case chiropractic
    case dentistry
    case dermatology
    case emergencyMedicine
    case endocrinology
    case endodontics
    case familyMedicine
    case gastroenterology
    case generalPractice
    case generalSurgery
    case geriatrics
    case gynecology
    case hematology
    case infectiousDisease
    case internalMedicine
    case maxillofacialSurgery
    case nephrology
    case neurology
    case neurosurgery
    case nutrition
    case obstetrics
    case oncology
    case ophthalmology
    case oralSurgery
    case orthodontics
    case orthopedicSurgery
    case otolaryngology
    case pathology
    case pediatrics
    case pediatricDentistry
    case periodontics
    case physicalMedicineRehab
    case plasticSurgery
    case prosthodontics
    case psychiatry
    case psychology
    case pulmonology
    case radiology
    case rheumatology
    case sportsMedicine
    case urology
    case vascularSurgery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .allergyImmunology:
            return "Allergy & Immunology"
        case .anesthesiology:
            return "Anesthesiology"
        case .cardiology:
            return "Cardiology"
        case .chiropractic:
            return "Chiropractic"
        case .dentistry:
            return "Dentistry"
        case .dermatology:
            return "Dermatology"
        case .emergencyMedicine:
            return "Emergency Medicine"
        case .endocrinology:
            return "Endocrinology"
        case .endodontics:
            return "Endodontics"
        case .familyMedicine:
            return "Family Medicine"
        case .gastroenterology:
            return "Gastroenterology"
        case .generalPractice:
            return "General Practice"
        case .generalSurgery:
            return "General Surgery"
        case .geriatrics:
            return "Geriatrics"
        case .gynecology:
            return "Gynecology"
        case .hematology:
            return "Hematology"
        case .infectiousDisease:
            return "Infectious Disease"
        case .internalMedicine:
            return "Internal Medicine"
        case .maxillofacialSurgery:
            return "Maxillofacial Surgery"
        case .nephrology:
            return "Nephrology"
        case .neurology:
            return "Neurology"
        case .neurosurgery:
            return "Neurosurgery"
        case .nutrition:
            return "Nutrition"
        case .obstetrics:
            return "Obstetrics"
        case .oncology:
            return "Oncology"
        case .ophthalmology:
            return "Ophthalmology"
        case .oralSurgery:
            return "Oral Surgery"
        case .orthodontics:
            return "Orthodontics"
        case .orthopedicSurgery:
            return "Orthopedic Surgery"
        case .otolaryngology:
            return "Otolaryngology (ENT)"
        case .pathology:
            return "Pathology"
        case .pediatrics:
            return "Pediatrics"
        case .pediatricDentistry:
            return "Pediatric Dentistry"
        case .periodontics:
            return "Periodontics"
        case .physicalMedicineRehab:
            return "Physical Medicine & Rehab"
        case .plasticSurgery:
            return "Plastic Surgery"
        case .prosthodontics:
            return "Prosthodontics"
        case .psychiatry:
            return "Psychiatry"
        case .psychology:
            return "Psychology"
        case .pulmonology:
            return "Pulmonology"
        case .radiology:
            return "Radiology"
        case .rheumatology:
            return "Rheumatology"
        case .sportsMedicine:
            return "Sports Medicine"
        case .urology:
            return "Urology"
        case .vascularSurgery:
            return "Vascular Surgery"
        }
    }
}

enum AccessDurationPreset: Int, CaseIterable, Identifiable {
    case threeDays = 3
    case sevenDays = 7
    case thirtyDays = 30

    var id: Int { rawValue }
    var title: String { "\(rawValue)-Day Access" }
}

enum AppointmentStatus: String, CaseIterable, Identifiable, Codable {
    case scheduled
    case confirmed
    case completed
    case cancelled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scheduled:
            return "Scheduled"
        case .confirmed:
            return "Confirmed"
        case .completed:
            return "Completed"
        case .cancelled:
            return "Cancelled"
        }
    }
}

enum PaymentStatus: String, CaseIterable, Identifiable, Codable {
    case pending
    case paid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pending:
            return "Pending"
        case .paid:
            return "Paid"
        }
    }
}

enum AccessStatus: String, CaseIterable, Identifiable, Codable {
    case active
    case expired
    case revoked

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active:
            return "Active"
        case .expired:
            return "Expired"
        case .revoked:
            return "Revoked"
        }
    }
}

enum MessageSenderRole: String, CaseIterable, Identifiable, Codable {
    case clinic
    case patient

    var id: String { rawValue }
}

