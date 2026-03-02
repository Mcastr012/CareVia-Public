import Foundation
import Combine
import UIKit
import FirebaseAuth
import FirebaseFirestore
import UserNotifications

final class ClinicViewModel: ObservableObject {
    @Published var profile: DoctorProfile = .preview(id: "preview")
    @Published var patients: [PatientRecord] = []
    @Published var appointments: [AppointmentRecord] = []
    @Published var payments: [PaymentRecord] = []
    @Published var accessGrants: [PatientAccessGrant] = []
    @Published var messages: [ClinicMessage] = []
    @Published var notifications: [ClinicNotificationItem] = []
    @Published var notificationsPermissionGranted = false
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var bannerMessage = ""

    private let repository: ClinicRepository
    private let localStore = ClinicLocalStore()
    private let reminderManager = AppointmentReminderManager()
    private var accessExpiryTicker: AnyCancellable?
    private var doctorId: String?
    private var hasLoadedAtLeastOnce = false

    private var resolvedDoctorId: String? {
        doctorId ?? Auth.auth().currentUser?.uid ?? (profile.id == "preview" ? nil : profile.id)
    }

    init(repository: ClinicRepository = FirestoreClinicRepository()) {
        self.repository = repository
        startAccessExpiryTicker()
    }

    deinit {
        accessExpiryTicker?.cancel()
    }

    func beginSession(doctorId: String, doctorName: String, clinicName: String, specialty: CareSpecialty) async {
        self.doctorId = doctorId

        if profile.id != doctorId {
            profile = DoctorProfile(
                id: doctorId,
                fullName: doctorName.isEmpty ? "Doctor" : doctorName,
                clinicName: clinicName.isEmpty ? "CareVia Clinic" : clinicName,
                specialty: specialty,
                plan: .basic
            )
        } else {
            if !doctorName.isEmpty {
                profile.fullName = doctorName
            }
            if !clinicName.isEmpty {
                profile.clinicName = clinicName
            }
            profile.specialty = specialty
        }

        if let cachedSnapshot = localStore.load(for: doctorId) {
            apply(snapshot: cachedSnapshot)
            hasLoadedAtLeastOnce = true
            rebuildInAppNotifications()
        }

        await refreshDashboard()
        await syncLocalReminders()
    }

    func endSession() {
        doctorId = nil
        hasLoadedAtLeastOnce = false
        patients = []
        appointments = []
        payments = []
        accessGrants = []
        messages = []
        notifications = []
        errorMessage = ""
        bannerMessage = ""
    }

    func refreshDashboard() async {
        guard let doctorId else { return }

        isLoading = true
        errorMessage = ""

        do {
            let snapshot = try await repository.fetchSnapshot(for: doctorId)
            var mergedSnapshot = snapshot
            if mergedSnapshot.profile.fullName == "Doctor" && !profile.fullName.isEmpty {
                mergedSnapshot.profile.fullName = profile.fullName
            }
            if mergedSnapshot.profile.clinicName == "CareVia Clinic" && !profile.clinicName.isEmpty {
                mergedSnapshot.profile.clinicName = profile.clinicName
            }
            if mergedSnapshot.profile.specialty == .generalPractice && profile.specialty != .generalPractice {
                mergedSnapshot.profile.specialty = profile.specialty
            }
            if (mergedSnapshot.profile.avatarBase64 == nil || mergedSnapshot.profile.avatarBase64?.isEmpty == true),
               let localAvatar = profile.avatarBase64,
               !localAvatar.isEmpty {
                mergedSnapshot.profile.avatarBase64 = localAvatar
            }
            apply(snapshot: mergedSnapshot)
            persistLocalSnapshot()
            syncAccessCodeIndexes()
            hasLoadedAtLeastOnce = true
        } catch {
            errorMessage = "Cloud sync unavailable right now. Using local mode."
            if let cachedSnapshot = localStore.load(for: doctorId) {
                apply(snapshot: cachedSnapshot)
                hasLoadedAtLeastOnce = true
            } else if !hasLoadedAtLeastOnce {
                apply(snapshot: .preview(doctorId: doctorId, profile: profile))
                hasLoadedAtLeastOnce = true
            }
        }

        refreshExpiredAccessWindows()
        rebuildInAppNotifications()
        isLoading = false
    }

    var unreadNotificationsCount: Int {
        notifications.count
    }

    func requestReminderPermissionFromUI() {
        Task {
            let granted = await reminderManager.requestAuthorizationIfNeeded()
            await MainActor.run {
                notificationsPermissionGranted = granted
            }
            if granted {
                await syncLocalReminders()
                await MainActor.run {
                    bannerMessage = "Appointment reminders are enabled."
                }
            } else {
                await MainActor.run {
                    errorMessage = "Enable notifications in iPhone Settings to receive reminders."
                }
            }
        }
    }

    func updatePlan(_ newPlan: CarePlan) async {
        profile.plan = newPlan
        persistLocalSnapshot()
        do {
            try await repository.upsertProfile(profile)
            bannerMessage = "Plan switched to \(newPlan.title)."
        } catch {
            errorMessage = "Could not update plan in cloud."
        }
    }

    @discardableResult
    func purchasePlan(_ newPlan: CarePlan, paymentMethodLabel: String, cardLast4: String?) async -> Bool {
        guard let doctorId = resolvedDoctorId else {
            errorMessage = "Session not ready. Please refresh and try again."
            return false
        }

        guard newPlan != profile.plan else {
            bannerMessage = "\(newPlan.title) is already active."
            return true
        }

        let cleanMethod = paymentMethodLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanMethod.isEmpty else {
            errorMessage = "Select a payment method to continue."
            return false
        }

        let methodDescriptor: String = {
            guard let cardLast4 = cardLast4, !cardLast4.isEmpty else { return cleanMethod }
            return "\(cleanMethod) ••••\(cardLast4)"
        }()

        let payment = PaymentRecord(
            doctorId: doctorId,
            patientId: doctorId,
            patientName: "CareVia \(newPlan.title) plan (\(methodDescriptor))",
            amount: Double(newPlan.monthlyPriceUSD),
            status: .paid
        )

        profile.plan = newPlan
        payments.insert(payment, at: 0)
        persistLocalSnapshot()
        rebuildInAppNotifications()

        do {
            try await repository.upsertPayment(payment)
            try await repository.upsertProfile(profile)
            bannerMessage = "\(newPlan.title) activated via \(methodDescriptor)."
        } catch {
            errorMessage = "Payment saved locally. Cloud sync for billing is currently unavailable."
        }

        return true
    }

    func updateClinicProfile(description: String, phone: String, address: String) async {
        profile.clinicDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.clinicPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.clinicAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        persistLocalSnapshot()

        do {
            try await repository.upsertProfile(profile)
            bannerMessage = "Clinic profile updated."
        } catch {
            errorMessage = "Saved locally. Cloud profile sync failed."
        }
    }

    func addPatient(name: String, email: String, phone: String, notes: String, birthdate: Date?, photoData: Data?) async {
        guard let effectiveDoctorId = resolvedDoctorId else {
            errorMessage = "Session not ready yet. Please pull down to refresh and try again."
            return
        }

        let patient = PatientRecord(
            doctorId: effectiveDoctorId,
            name: name,
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            phone: phone,
            birthdate: birthdate,
            notes: notes.isEmpty ? "No clinical notes yet." : notes,
            photoBase64: optimizedImageBase64(from: photoData)
        )

        patients.insert(patient, at: 0)
        persistLocalSnapshot()
        rebuildInAppNotifications()

        do {
            try await repository.upsertPatient(patient)
            bannerMessage = "Patient created."
        } catch {
            errorMessage = "Patient saved locally. Cloud save failed."
        }
    }

    func updateDoctorAvatar(_ imageData: Data?) async {
        profile.avatarBase64 = optimizedImageBase64(from: imageData)
        persistLocalSnapshot()
        do {
            try await repository.upsertProfile(profile)
            bannerMessage = "Profile photo updated."
        } catch {
            errorMessage = "Could not sync profile photo."
        }
    }

    func updatePatientPhoto(patientId: String, imageData: Data?) async {
        guard let index = patients.firstIndex(where: { $0.id == patientId }) else { return }
        var updated = patients[index]
        updated.photoBase64 = optimizedImageBase64(from: imageData)
        patients[index] = updated
        persistLocalSnapshot()

        do {
            try await repository.upsertPatient(updated)
            bannerMessage = "Patient photo updated."
        } catch {
            errorMessage = "Could not sync patient photo."
        }
    }

    @discardableResult
    func addAppointment(for patient: PatientRecord, date: Date, reason: String) async -> Bool {
        guard let effectiveDoctorId = resolvedDoctorId else {
            errorMessage = "Session not ready yet. Pull to refresh and try again."
            return false
        }

        let appointment = AppointmentRecord(
            doctorId: effectiveDoctorId,
            patientId: patient.id,
            patientName: patient.name,
            date: date,
            status: .scheduled,
            reason: reason
        )

        appointments.append(appointment)
        appointments.sort { $0.date < $1.date }
        persistLocalSnapshot()
        rebuildInAppNotifications()
        await syncLocalReminders()

        do {
            try await repository.upsertAppointment(appointment)
            bannerMessage = "Appointment scheduled."
        } catch {
            errorMessage = "Appointment saved locally. Cloud save failed."
        }

        return true
    }

    @discardableResult
    func rescheduleAppointment(_ appointmentId: String, to newDate: Date) async -> Bool {
        guard let index = appointments.firstIndex(where: { $0.id == appointmentId }) else {
            errorMessage = "Appointment not found."
            return false
        }

        appointments[index].date = newDate
        if appointments[index].status == .cancelled || appointments[index].status == .completed {
            appointments[index].status = .scheduled
        }
        appointments.sort { $0.date < $1.date }
        persistLocalSnapshot()
        rebuildInAppNotifications()
        await syncLocalReminders()

        do {
            try await repository.upsertAppointment(appointments[index])
            bannerMessage = "Appointment rescheduled."
        } catch {
            errorMessage = "Rescheduled locally. Cloud save failed."
        }

        return true
    }

    func addPayment(for patient: PatientRecord, amount: Double, status: PaymentStatus) async {
        guard let doctorId = resolvedDoctorId else { return }

        let payment = PaymentRecord(
            doctorId: doctorId,
            patientId: patient.id,
            patientName: patient.name,
            amount: amount,
            status: status
        )

        payments.insert(payment, at: 0)
        persistLocalSnapshot()
        rebuildInAppNotifications()

        do {
            try await repository.upsertPayment(payment)
        } catch {
            errorMessage = "Payment saved locally. Cloud save failed."
        }
    }

    func markPaymentAsPaid(_ paymentId: String) async {
        guard let index = payments.firstIndex(where: { $0.id == paymentId }) else { return }

        var updated = payments[index]
        updated.status = .paid
        updated.date = .now
        payments[index] = updated
        persistLocalSnapshot()
        rebuildInAppNotifications()

        do {
            try await repository.upsertPayment(updated)
            bannerMessage = "Payment marked as paid."
        } catch {
            errorMessage = "Could not sync payment status."
        }
    }

    func grantAccess(to patient: PatientRecord, days: Int, summary: String) async -> PatientAccessGrant? {
        guard let doctorId = resolvedDoctorId else { return nil }

        refreshExpiredAccessWindows()

        guard canCreateNewConversation else {
            errorMessage = "Plan limit reached. Upgrade to open more active conversations."
            return nil
        }

        let expiresAt = Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now
        let code = Self.generateAccessCode()

        let grant = PatientAccessGrant(
            doctorId: doctorId,
            patientId: patient.id,
            patientName: patient.name,
            accessCode: code,
            createdAt: .now,
            expiresAt: expiresAt,
            status: .active,
            consultationSummary: summary.isEmpty ? "Post-consultation follow-up" : summary
        )

        accessGrants.insert(grant, at: 0)
        persistLocalSnapshot()
        rebuildInAppNotifications()

        do {
            try await repository.upsertAccessGrant(grant)
            try? await repository.upsertAccessCodeIndex(for: grant)
            bannerMessage = "Access granted. Share code \(grant.accessCode)."
        } catch {
            errorMessage = "Access granted locally. Cloud sync failed."
        }

        return grant
    }

    func revokeAccess(grantId: String) async {
        guard let index = accessGrants.firstIndex(where: { $0.id == grantId }) else { return }
        var grant = accessGrants[index]
        grant.status = .revoked
        accessGrants[index] = grant
        persistLocalSnapshot()
        rebuildInAppNotifications()

        do {
            try await repository.upsertAccessGrant(grant)
            try? await repository.upsertAccessCodeIndex(for: grant)
            bannerMessage = "Patient access revoked."
        } catch {
            errorMessage = "Could not sync revoke action."
        }
    }

    func sendClinicMessage(text: String, grantId: String, imageData: Data? = nil) async {
        guard let doctorId = resolvedDoctorId else { return }
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageBase64 = optimizedImageBase64(from: imageData)
        guard !cleanedText.isEmpty || imageBase64 != nil else { return }

        refreshExpiredAccessWindows()
        guard let grant = accessGrants.first(where: { $0.id == grantId }) else { return }
        guard grant.isCurrentlyActive else {
            errorMessage = "Access window expired. Open a new patient channel."
            return
        }

        let message = ClinicMessage(
            doctorId: doctorId,
            grantId: grantId,
            senderRole: .clinic,
            senderLabel: profile.clinicName,
            text: cleanedText,
            imageBase64: imageBase64
        )

        messages.append(message)
        persistLocalSnapshot()

        do {
            try await repository.upsertMessage(message)
        } catch {
            errorMessage = "Message sent locally. Cloud sync failed."
        }
    }

    func simulatePatientReply(grantId: String) async {
        guard let doctorId = resolvedDoctorId else { return }
        guard let grant = accessGrants.first(where: { $0.id == grantId }) else { return }
        guard grant.isCurrentlyActive else { return }

        let canned = [
            "Thank you, doctor. Symptoms are better today.",
            "Can I continue the medication tonight?",
            "I uploaded a photo of the area for review."
        ].randomElement() ?? "Thank you!"

        let message = ClinicMessage(
            doctorId: doctorId,
            grantId: grantId,
            senderRole: .patient,
            senderLabel: grant.patientName,
            text: canned
        )

        messages.append(message)
        persistLocalSnapshot()

        do {
            try await repository.upsertMessage(message)
        } catch {
            errorMessage = "Demo reply added locally."
        }
    }

    func messagesForGrant(_ grantId: String) -> [ClinicMessage] {
        messages
            .filter { $0.grantId == grantId }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func activeGrantForPatient(_ patientId: String) -> PatientAccessGrant? {
        refreshExpiredAccessWindows()
        return accessGrants
            .filter { $0.patientId == patientId && $0.isCurrentlyActive }
            .sorted { $0.expiresAt > $1.expiresAt }
            .first
    }

    var todayAppointmentsCount: Int {
        appointments.filter { Calendar.current.isDateInToday($0.date) }.count
    }

    var todayRevenue: Double {
        payments
            .filter { $0.status == .paid && Calendar.current.isDateInToday($0.date) }
            .map(\.amount)
            .reduce(0, +)
    }

    var pendingPaymentsCount: Int {
        payments.filter { $0.status == .pending }.count
    }

    var upcomingAppointments: [AppointmentRecord] {
        appointments.filter { $0.date >= .now }.sorted { $0.date < $1.date }
    }

    var activeAccessCount: Int {
        accessGrants.filter(\.isCurrentlyActive).count
    }

    var expiringSoonGrants: [PatientAccessGrant] {
        let window = Date().addingTimeInterval(60 * 60 * 24 * 2)
        return accessGrants
            .filter { $0.isCurrentlyActive && $0.expiresAt <= window }
            .sorted { $0.expiresAt < $1.expiresAt }
    }

    var conversationCountThisMonth: Int {
        let now = Date()
        return accessGrants.filter {
            Calendar.current.isDate($0.createdAt, equalTo: now, toGranularity: .month)
            && Calendar.current.isDate($0.createdAt, equalTo: now, toGranularity: .year)
        }.count
    }

    var activeConversationCount: Int {
        accessGrants.filter(\.isCurrentlyActive).count
    }

    var canCreateNewConversation: Bool {
        activeConversationCount < profile.plan.activeConversationLimit
    }

    var planUsageText: String {
        "\(activeConversationCount) / \(profile.plan.activeConversationLimit) active conversations"
    }

    var pendingPayments: [PaymentRecord] {
        payments.filter { $0.status == .pending }
    }

    var paidPayments: [PaymentRecord] {
        payments.filter { $0.status == .paid }
    }

    func clearBanner() {
        bannerMessage = ""
    }

    private func apply(snapshot: ClinicSnapshot) {
        profile = snapshot.profile
        patients = snapshot.patients.sorted { $0.name < $1.name }
        appointments = snapshot.appointments.sorted { $0.date < $1.date }
        payments = snapshot.payments.sorted { $0.date > $1.date }
        accessGrants = snapshot.accessGrants.sorted { $0.createdAt > $1.createdAt }
        messages = snapshot.messages.sorted { $0.createdAt < $1.createdAt }
    }

    private func refreshExpiredAccessWindows() {
        var changed = false
        for index in accessGrants.indices {
            if accessGrants[index].status == .active && accessGrants[index].expiresAt <= .now {
                accessGrants[index].status = .expired
                changed = true
            }
        }

        guard changed else { return }
        persistLocalSnapshot()
        rebuildInAppNotifications()

        Task {
            for grant in accessGrants where grant.status == .expired {
                try? await repository.upsertAccessGrant(grant)
                try? await repository.upsertAccessCodeIndex(for: grant)
            }
        }
    }

    private func syncAccessCodeIndexes() {
        Task {
            for grant in accessGrants {
                try? await repository.upsertAccessCodeIndex(for: grant)
            }
        }
    }

    private func rebuildInAppNotifications() {
        var items: [ClinicNotificationItem] = []
        let now = Date()

        for appointment in upcomingAppointments.prefix(6) {
            let interval = appointment.date.timeIntervalSince(now)
            guard interval > 0 else { continue }

            if interval <= 60 * 60 * 24 {
                let label: String
                if interval < 3600 {
                    let minutes = max(1, Int(interval / 60))
                    label = "In \(minutes)m"
                } else {
                    let hours = max(1, Int(interval / 3600))
                    label = "In \(hours)h"
                }

                items.append(
                    ClinicNotificationItem(
                        id: "appt-\(appointment.id)",
                        title: "Upcoming Appointment",
                        message: "\(appointment.patientName) • \(label)",
                        date: appointment.date,
                        symbol: "calendar.badge.clock"
                    )
                )
            }
        }

        if pendingPaymentsCount > 0 {
            items.append(
                ClinicNotificationItem(
                    id: "payments-pending",
                    title: "Pending Payments",
                    message: "\(pendingPaymentsCount) payments need follow-up.",
                    date: now,
                    symbol: "creditcard.fill"
                )
            )
        }

        if !expiringSoonGrants.isEmpty {
            items.append(
                ClinicNotificationItem(
                    id: "channels-expiring",
                    title: "Channels Expiring Soon",
                    message: "\(expiringSoonGrants.count) patient channels expire within 48h.",
                    date: now.addingTimeInterval(60),
                    symbol: "message.badge.filled.fill"
                )
            )
        }

        notifications = items.sorted { $0.date > $1.date }
    }

    private func syncLocalReminders() async {
        let granted = await reminderManager.isAuthorized()
        notificationsPermissionGranted = granted
        guard granted else { return }
        await reminderManager.scheduleReminders(for: appointments)
    }

    private func persistLocalSnapshot() {
        guard let doctorId = resolvedDoctorId ?? (profile.id == "preview" ? nil : profile.id) else { return }
        let snapshot = ClinicSnapshot(
            profile: profile,
            patients: patients,
            appointments: appointments,
            payments: payments,
            accessGrants: accessGrants,
            messages: messages
        )
        localStore.save(snapshot: snapshot, for: doctorId)
    }

    private static func generateAccessCode() -> String {
        let random = Int.random(in: 100000...999999)
        return "CV\(random)"
    }

    private func optimizedImageBase64(from rawData: Data?) -> String? {
        guard let rawData, let image = UIImage(data: rawData) else { return nil }
        let resized = image.resizedMaintainingAspect(maxDimension: 720)
        guard let jpegData = resized.jpegData(compressionQuality: 0.72) else { return nil }
        return jpegData.base64EncodedString()
    }

    private func startAccessExpiryTicker() {
        accessExpiryTicker = Timer
            .publish(every: 30, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.refreshExpiredAccessWindows()
                self.rebuildInAppNotifications()
            }
    }
}
