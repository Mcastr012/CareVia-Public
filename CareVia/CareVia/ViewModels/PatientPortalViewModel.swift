import Foundation
import Combine
import UIKit
import FirebaseAuth
import FirebaseFirestore

final class PatientPortalViewModel: ObservableObject {
    @Published var authFullName = ""
    @Published var authEmail = ""
    @Published var authPassword = ""
    @Published var authConfirmPassword = ""
    @Published var accessCodeInput = ""
    @Published var patientDisplayName = ""
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var bannerMessage = ""
    @Published private(set) var isPatientAuthenticated = false
    @Published private(set) var patientAccountName = ""
    @Published private(set) var patientAccountEmail = ""
    @Published private(set) var linkedDoctors: [PatientDoctorConnection] = []
    @Published private(set) var grant: PatientAccessGrant?
    @Published private(set) var messages: [ClinicMessage] = []

    private let db = Firestore.firestore()
    private let patientAccountStore = PatientAccountStore()
    private var refreshTicker: AnyCancellable?
    private let patientSessionId: String
    private var storedAccount: StoredPatientAccount?

    var isConnected: Bool {
        grant != nil
    }

    var canSendMessages: Bool {
        grant?.isCurrentlyActive == true
    }

    var hasStoredPatientAccount: Bool {
        storedAccount != nil
    }

    func registerPatientAccount() {
        let name = authFullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = authEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let password = authPassword
        let confirm = authConfirmPassword

        guard !name.isEmpty else {
            errorMessage = "Full name is required."
            return
        }
        guard !email.isEmpty, email.contains("@"), email.contains(".") else {
            errorMessage = "Enter a valid email."
            return
        }
        guard password.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return
        }
        guard password == confirm else {
            errorMessage = "Passwords do not match."
            return
        }

        let account = StoredPatientAccount(
            id: UUID().uuidString,
            fullName: name,
            email: email,
            password: password,
            createdAt: .now
        )

        storedAccount = account
        patientAccountStore.saveAccount(account)
        patientAccountStore.saveActiveSession(true)

        isPatientAuthenticated = true
        patientAccountName = account.fullName
        patientAccountEmail = account.email
        patientDisplayName = account.fullName
        authPassword = ""
        authConfirmPassword = ""
        errorMessage = ""
        bannerMessage = "Patient account created."
    }

    func signInPatientAccount() {
        let email = authEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let password = authPassword

        guard let storedAccount else {
            errorMessage = "No patient account found. Create one first."
            return
        }

        guard storedAccount.email == email else {
            errorMessage = "Email does not match the saved patient account."
            return
        }

        guard storedAccount.password == password else {
            errorMessage = "Incorrect password."
            return
        }

        patientAccountStore.saveActiveSession(true)
        isPatientAuthenticated = true
        patientAccountName = storedAccount.fullName
        patientAccountEmail = storedAccount.email
        if patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            patientDisplayName = storedAccount.fullName
        }
        authPassword = ""
        authConfirmPassword = ""
        errorMessage = ""
        bannerMessage = "Signed in."
    }

    func signOutPatientAccount() {
        disconnect()
        patientAccountStore.saveActiveSession(false)
        isPatientAuthenticated = false
        authPassword = ""
        authConfirmPassword = ""
        bannerMessage = "Signed out."
    }

    init() {
        let defaultsKey = "carevia.patient.session.id"
        if let existing = UserDefaults.standard.string(forKey: defaultsKey), !existing.isEmpty {
            patientSessionId = existing
        } else {
            let generated = UUID().uuidString
            UserDefaults.standard.set(generated, forKey: defaultsKey)
            patientSessionId = generated
        }

        storedAccount = patientAccountStore.loadAccount()
        isPatientAuthenticated = patientAccountStore.loadActiveSession()
        linkedDoctors = patientAccountStore.loadDoctorConnections()

        if let storedAccount {
            authFullName = storedAccount.fullName
            authEmail = storedAccount.email
            patientAccountName = storedAccount.fullName
            patientAccountEmail = storedAccount.email
            if patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                patientDisplayName = storedAccount.fullName
            }
        } else {
            isPatientAuthenticated = false
        }

        startRefreshTicker()
    }

    deinit {
        refreshTicker?.cancel()
    }

    func connect() async {
        guard isPatientAuthenticated else {
            errorMessage = "Sign in to your patient account first."
            return
        }

        let parsedInput = parseAccessInput(from: accessCodeInput)
        let code = parsedInput.code
        let grantId = parsedInput.grantId

        guard !code.isEmpty || !(grantId?.isEmpty ?? true) else {
            errorMessage = "Enter the access code from your clinic."
            return
        }

        isLoading = true
        errorMessage = ""
        bannerMessage = ""

        do {
            let isAuthenticatedSession = try await ensurePatientSessionAuthentication()
            guard let loadedGrant = try await resolveGrant(code: code, grantId: grantId) else {
                errorMessage = "Code not found. Ask your clinic for a valid access code."
                isLoading = false
                return
            }

            guard loadedGrant.isCurrentlyActive else {
                errorMessage = "This access window is no longer active."
                isLoading = false
                return
            }

            grant = loadedGrant
            accessCodeInput = loadedGrant.accessCode

            let preferredName = patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
            if preferredName.isEmpty {
                patientDisplayName = patientAccountName.isEmpty ? loadedGrant.patientName : patientAccountName
            }

            await upsertPatientProfile(for: loadedGrant)
            let clinicName = await fetchClinicName(for: loadedGrant.doctorId)
            rememberDoctorConnection(grant: loadedGrant, clinicName: clinicName)
            await refresh()
            bannerMessage = isAuthenticatedSession
                ? "Secure channel connected."
                : "Secure channel connected (guest mode)."
        } catch {
            errorMessage = mapPortalError(error)
        }

        isLoading = false
    }

    func disconnect() {
        grant = nil
        messages = []
        bannerMessage = ""
        errorMessage = ""
    }

    func refresh() async {
        guard let existingGrant = grant else { return }
        do {
            _ = try await ensurePatientSessionAuthentication()
            let freshGrantSnapshot = try await db.collection("access_grants").document(existingGrant.id).getDocument()
            guard
                let grantData = freshGrantSnapshot.data(),
                let freshGrant = PatientAccessGrant(id: freshGrantSnapshot.documentID, data: grantData)
            else {
                errorMessage = "Access window no longer exists."
                disconnect()
                return
            }
            grant = freshGrant

            let messageSnapshot = try await db.collection("messages")
                .whereField("grantId", isEqualTo: freshGrant.id)
                .order(by: "createdAt", descending: false)
                .getDocuments()

            messages = messageSnapshot.documents.compactMap { ClinicMessage(id: $0.documentID, data: $0.data()) }

            if !freshGrant.isCurrentlyActive {
                bannerMessage = "This channel has expired."
            }
            await touchPatientProfile(for: freshGrant)
        } catch {
            errorMessage = mapPortalError(error)
        }
    }

    func sendPatientMessage(text: String, imageData: Data? = nil) async {
        guard let activeGrant = grant else { return }
        guard activeGrant.isCurrentlyActive else {
            errorMessage = "This channel is no longer active."
            return
        }

        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageBase64 = optimizedImageBase64(from: imageData)
        guard !cleanedText.isEmpty || imageBase64 != nil else { return }

        let sender = patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? activeGrant.patientName
            : patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)

        let message = ClinicMessage(
            doctorId: activeGrant.doctorId,
            grantId: activeGrant.id,
            senderRole: .patient,
            senderLabel: sender,
            text: cleanedText,
            imageBase64: imageBase64
        )

        messages.append(message)
        do {
            _ = try await ensurePatientSessionAuthentication()
            try await db.collection("messages").document(message.id).setData(message.firestoreData, merge: true)
            await touchPatientProfile(for: activeGrant)
        } catch {
            errorMessage = mapPortalError(error)
        }
    }

    private func parseAccessInput(from rawInput: String) -> (code: String, grantId: String?) {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("", nil) }

        if let components = URLComponents(string: trimmed) {
            let code = components.queryItems?.first(where: { $0.name.lowercased() == "code" })?.value?
                .uppercased()
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let grantId = components.queryItems?.first(where: {
                let key = $0.name.lowercased()
                return key == "grant" || key == "grantid" || key == "id"
            })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !code.isEmpty || !(grantId?.isEmpty ?? true) {
                return (code, grantId)
            }
        }

        if let url = URL(string: trimmed),
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let code = components.queryItems?.first(where: { $0.name.lowercased() == "code" })?.value {
            let grantId = components.queryItems?.first(where: {
                let key = $0.name.lowercased()
                return key == "grant" || key == "grantid" || key == "id"
            })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines), grantId)
        }

        return (trimmed.uppercased(), nil)
    }

    private func startRefreshTicker() {
        refreshTicker = Timer
            .publish(every: 8, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, self.grant != nil else { return }
                Task { await self.refresh() }
            }
    }

    private func optimizedImageBase64(from rawData: Data?) -> String? {
        guard let rawData, let image = UIImage(data: rawData) else { return nil }
        let resized = image.resizedMaintainingAspect(maxDimension: 720)
        guard let jpegData = resized.jpegData(compressionQuality: 0.72) else { return nil }
        return jpegData.base64EncodedString()
    }

    private func ensurePatientSessionAuthentication() async throws -> Bool {
        if Auth.auth().currentUser != nil {
            return true
        }

        do {
            _ = try await Auth.auth().signInAnonymously()
            return true
        } catch {
            let nsError = error as NSError
            let authCode = AuthErrorCode(_bridgedNSError: nsError)?.code
            let normalizedMessage = nsError.localizedDescription.lowercased()
            let isAdminRestricted = authCode == .operationNotAllowed
                || authCode == .adminRestrictedOperation
                || nsError.code == AuthErrorCode.operationNotAllowed.rawValue
                || nsError.code == AuthErrorCode.adminRestrictedOperation.rawValue
                || normalizedMessage.contains("restricted to administrators only")
                || normalizedMessage.contains("operation not allowed")
                || normalizedMessage.contains("sign-in provider is disabled")

            if isAdminRestricted {
                // Continue without Firebase Auth user. Firestore rules must allow guest access.
                return false
            }
            throw error
        }
    }

    private func resolveGrant(code: String, grantId: String?) async throws -> PatientAccessGrant? {
        let collections = ["access_grants", "accessGrants"]

        if let grantId = grantId?.trimmingCharacters(in: .whitespacesAndNewlines), !grantId.isEmpty {
            for collectionName in collections {
                let snapshot = try await db.collection(collectionName).document(grantId).getDocument()
                if let data = snapshot.data(), let grant = PatientAccessGrant(id: snapshot.documentID, data: data) {
                    return grant
                }
            }
        }

        guard !code.isEmpty else { return nil }

        if let indexSnapshot = try? await db.collection("access_codes").document(code).getDocument(),
           let indexData = indexSnapshot.data(),
           let indexedGrantId = indexData["grantId"] as? String,
           !indexedGrantId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            for collectionName in collections {
                let snapshot = try await db.collection(collectionName).document(indexedGrantId).getDocument()
                if let data = snapshot.data(),
                   let grant = PatientAccessGrant(id: snapshot.documentID, data: data) {
                    return grant
                }
            }
        }

        for collectionName in collections {
            let snapshot = try await db.collection(collectionName)
                .whereField("accessCode", isEqualTo: code)
                .limit(to: 1)
                .getDocuments()
            if let doc = snapshot.documents.first,
               let grant = PatientAccessGrant(id: doc.documentID, data: doc.data()) {
                return grant
            }
        }

        return nil
    }

    private func fetchClinicName(for doctorId: String) async -> String {
        do {
            let snapshot = try await db.collection("users").document(doctorId).getDocument()
            guard let data = snapshot.data() else { return "CareVia Clinic" }
            if let clinicName = data["clinicName"] as? String,
               !clinicName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return clinicName
            }
            if let fullName = data["fullName"] as? String,
               !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return fullName
            }
        } catch {
            // Non-blocking fallback.
        }
        return "CareVia Clinic"
    }

    private func rememberDoctorConnection(grant: PatientAccessGrant, clinicName: String) {
        let record = PatientDoctorConnection(
            id: grant.id,
            doctorId: grant.doctorId,
            clinicName: clinicName,
            accessCode: grant.accessCode,
            consultationSummary: grant.consultationSummary,
            expiresAt: grant.expiresAt,
            connectedAt: .now
        )

        if let existingIndex = linkedDoctors.firstIndex(where: { $0.id == record.id }) {
            linkedDoctors[existingIndex] = record
        } else {
            linkedDoctors.insert(record, at: 0)
        }
        linkedDoctors.sort { $0.connectedAt > $1.connectedAt }
        patientAccountStore.saveDoctorConnections(linkedDoctors)
    }

    private func upsertPatientProfile(for activeGrant: PatientAccessGrant) async {
        let displayName = normalizedPatientName(defaultName: activeGrant.patientName)
        let profileDocId = "\(activeGrant.id)_\(patientSessionId)"
        let payload: [String: Any] = [
            "grantId": activeGrant.id,
            "doctorId": activeGrant.doctorId,
            "patientId": activeGrant.patientId,
            "accessCode": activeGrant.accessCode,
            "displayName": displayName,
            "patientName": activeGrant.patientName,
            "lastSeenAt": Timestamp(date: .now),
            "joinedAt": Timestamp(date: .now),
            "platform": "ios"
        ]

        do {
            try await db.collection("patient_profiles").document(profileDocId).setData(payload, merge: true)
        } catch {
            // Non-blocking for patient access flow.
        }
    }

    private func touchPatientProfile(for activeGrant: PatientAccessGrant) async {
        let displayName = normalizedPatientName(defaultName: activeGrant.patientName)
        let profileDocId = "\(activeGrant.id)_\(patientSessionId)"
        let payload: [String: Any] = [
            "grantId": activeGrant.id,
            "doctorId": activeGrant.doctorId,
            "patientId": activeGrant.patientId,
            "accessCode": activeGrant.accessCode,
            "displayName": displayName,
            "patientName": activeGrant.patientName,
            "lastSeenAt": Timestamp(date: .now),
            "platform": "ios"
        ]

        do {
            try await db.collection("patient_profiles").document(profileDocId).setData(payload, merge: true)
        } catch {
            // Non-blocking for patient access flow.
        }
    }

    private func normalizedPatientName(defaultName: String) -> String {
        let cleaned = patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? defaultName : cleaned
    }

    private func mapPortalError(_ error: Error) -> String {
        let nsError = error as NSError
        let normalizedMessage = nsError.localizedDescription.lowercased()

        if normalizedMessage.contains("restricted to administrators only")
            || normalizedMessage.contains("operation not allowed")
            || normalizedMessage.contains("sign-in provider is disabled") {
            return "Patient access is blocked by Firebase Auth settings. Enable Anonymous sign-in and allow user creation in Firebase Authentication settings."
        }

        if nsError.domain == AuthErrorDomain,
           let authError = AuthErrorCode(_bridgedNSError: nsError) {
            switch authError.code {
            case .operationNotAllowed, .adminRestrictedOperation:
                return "Patient access is blocked by Firebase Auth settings. Enable Anonymous sign-in and allow user creation in Firebase Authentication settings."
            case .networkError:
                return "Unable to connect right now. Check your internet and try again."
            default:
                return "Authentication failed in patient portal. Please try again."
            }
        }
        if nsError.domain == FirestoreErrorDomain,
           let code = FirestoreErrorCode.Code(rawValue: nsError.code) {
            switch code {
            case .permissionDenied:
                return "Access is blocked by Firestore rules for patient portal. Please update rules for patient access."
            case .unavailable, .deadlineExceeded:
                return "Unable to connect right now. Check your internet and try again."
            default:
                return nsError.localizedDescription
            }
        }
        return nsError.localizedDescription
    }
}

