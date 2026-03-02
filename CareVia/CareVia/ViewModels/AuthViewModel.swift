import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore
import FirebaseCore
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

final class AuthViewModel: ObservableObject {
    @Published var email = ""
    @Published var password = ""
    @Published var registerFullName = ""
    @Published var registerClinicName = ""
    @Published var registerSpecialty: CareSpecialty = .generalPractice
    @Published var registerAvatarData: Data?
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var doctorDisplayName = ""
    @Published var clinicDisplayName = ""
    @Published var specialty: CareSpecialty = .generalPractice
    @Published var isBiometricAvailable = false
    @Published var canUseBiometricSignIn = false
    @Published var biometricButtonTitle = "Use Face ID"

    private let db = Firestore.firestore()
    private let credentialStore = CredentialStore()
    private let biometricAuth = BiometricAuthService()

    var currentDoctorID: String? {
        Auth.auth().currentUser?.uid
    }

    init() {
        isAuthenticated = Auth.auth().currentUser != nil
        isBiometricAvailable = biometricAuth.isAvailable
        biometricButtonTitle = biometricAuth.buttonTitle
        if let saved = credentialStore.load() {
            email = saved.email
            canUseBiometricSignIn = isBiometricAvailable
        }

        if let user = Auth.auth().currentUser {
            doctorDisplayName = user.displayName ?? user.email ?? "Doctor"
            Task { await loadProfileIfNeeded(for: user.uid) }
        }
    }

    func signIn() async {
        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Email is required."
            return
        }

        guard !password.isEmpty else {
            errorMessage = "Password is required."
            return
        }

        isLoading = true
        errorMessage = ""

        do {
            let authResult = try await Auth.auth().signIn(withEmail: email, password: password)
            doctorDisplayName = authResult.user.displayName ?? authResult.user.email ?? "Doctor"
            await loadProfileIfNeeded(for: authResult.user.uid)
            credentialStore.save(email: email, password: password)
            canUseBiometricSignIn = isBiometricAvailable
            isAuthenticated = true
        } catch {
            errorMessage = authErrorMessage(error)
        }

        isLoading = false
    }

    func createAccount() async {
        guard !registerFullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Full name is required."
            return
        }

        guard !registerClinicName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Clinic name is required."
            return
        }

        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Email is required."
            return
        }

        guard password.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return
        }

        isLoading = true
        errorMessage = ""

        do {
            let authResult = try await Auth.auth().createUser(withEmail: email, password: password)
            let user = authResult.user

            let profileUpdate = user.createProfileChangeRequest()
            profileUpdate.displayName = registerFullName
            try await profileUpdate.commitChanges()

            let profile = DoctorProfile(
                id: user.uid,
                fullName: registerFullName,
                clinicName: registerClinicName,
                specialty: registerSpecialty,
                plan: .basic,
                avatarBase64: optimizedImageBase64(from: registerAvatarData)
            )

            try await db.collection("users").document(user.uid).setData(profile.firestoreData, merge: true)

            doctorDisplayName = registerFullName
            clinicDisplayName = registerClinicName
            specialty = registerSpecialty
            credentialStore.save(email: email, password: password)
            canUseBiometricSignIn = isBiometricAvailable
            registerAvatarData = nil
            isAuthenticated = true
        } catch {
            errorMessage = authErrorMessage(error)
        }

        isLoading = false
    }

    func signInWithBiometrics() async {
        guard isBiometricAvailable else {
            errorMessage = "Face ID is not available on this device."
            return
        }

        guard canUseBiometricSignIn, let saved = credentialStore.load() else {
            errorMessage = "Sign in once with email and password to enable Face ID login."
            return
        }

        isLoading = true
        errorMessage = ""

        do {
            try await biometricAuth.authenticate(
                reason: "Use Face ID to sign in to CareVia"
            )

            email = saved.email
            password = saved.password

            let authResult = try await Auth.auth().signIn(withEmail: saved.email, password: saved.password)
            doctorDisplayName = authResult.user.displayName ?? authResult.user.email ?? "Doctor"
            await loadProfileIfNeeded(for: authResult.user.uid)
            isAuthenticated = true
        } catch let biometricError as BiometricAuthService.BiometricError {
            errorMessage = biometricError.userMessage
        } catch {
            errorMessage = authErrorMessage(error)
        }

        isLoading = false
    }

    @MainActor
    func signInWithGoogle() async {
        isLoading = true
        errorMessage = ""

        #if canImport(GoogleSignIn)
        let clientID =
            FirebaseApp.app()?.options.clientID
            ?? googleClientIDFromPlist()
            ?? clientIDFromReversedClientID()
        guard let clientID, !clientID.isEmpty else {
            errorMessage = "Missing CLIENT_ID in GoogleService-Info.plist. Re-download the plist from Firebase and replace it in Xcode."
            isLoading = false
            return
        }

        guard
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
            let rootVC = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else {
            errorMessage = "Could not open Google Sign-In."
            isLoading = false
            return
        }

        do {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
            let signInResult = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootVC)
            guard let idToken = signInResult.user.idToken?.tokenString else {
                errorMessage = "Google token not received."
                isLoading = false
                return
            }

            let accessToken = signInResult.user.accessToken.tokenString
            let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: accessToken)
            let authResult = try await Auth.auth().signIn(with: credential)
            let user = authResult.user

            doctorDisplayName = user.displayName ?? user.email ?? "Doctor"
            email = user.email ?? email

            let docRef = db.collection("users").document(user.uid)
            let existing = try await docRef.getDocument()
            if !existing.exists {
                let profile = DoctorProfile(
                    id: user.uid,
                    fullName: doctorDisplayName.isEmpty ? "Doctor" : doctorDisplayName,
                    clinicName: "CareVia Clinic",
                    specialty: .generalPractice,
                    plan: .basic
                )
                try await docRef.setData(profile.firestoreData, merge: true)
            }

            await loadProfileIfNeeded(for: user.uid)
            isAuthenticated = true
        } catch {
            errorMessage = error.localizedDescription
        }
        #else
        errorMessage = "Google Sign-In SDK is not installed yet. Add GoogleSignIn-iOS package in Xcode."
        #endif

        isLoading = false
    }

    func signOut() {
        do {
            try Auth.auth().signOut()
            isAuthenticated = false
            if let saved = credentialStore.load() {
                email = saved.email
                canUseBiometricSignIn = isBiometricAvailable
            } else {
                email = ""
                canUseBiometricSignIn = false
            }
            password = ""
            doctorDisplayName = ""
            clinicDisplayName = ""
            errorMessage = ""
        } catch {
            errorMessage = "Could not sign out. Try again."
        }
    }

    private func loadProfileIfNeeded(for userId: String) async {
        guard clinicDisplayName.isEmpty || doctorDisplayName.isEmpty else { return }

        do {
            let snapshot = try await db.collection("users").document(userId).getDocument()
            guard let data = snapshot.data() else { return }
            if let profile = DoctorProfile(id: userId, data: data) {
                doctorDisplayName = profile.fullName
                clinicDisplayName = profile.clinicName
                specialty = profile.specialty
            }
        } catch {
            // Keep fallback values when profile cannot load.
        }
    }

    private func authErrorMessage(_ error: Error) -> String {
        let nsError = error as NSError
        guard let authError = AuthErrorCode(_bridgedNSError: nsError) else {
            return "Authentication failed. Please try again."
        }
        let authCode = authError.code

        switch authCode {
        case .wrongPassword, .invalidEmail, .userNotFound:
            return "Invalid email or password."
        case .emailAlreadyInUse:
            return "This email is already registered."
        case .networkError:
            return "Network error. Please check your connection."
        default:
            return "Authentication failed. Please try again."
        }
    }

    private func optimizedImageBase64(from rawData: Data?) -> String? {
        guard let rawData, let image = UIImage(data: rawData) else { return nil }
        let resized = image.resizedMaintainingAspect(maxDimension: 640)
        guard let jpegData = resized.jpegData(compressionQuality: 0.72) else { return nil }
        return jpegData.base64EncodedString()
    }

    private func googleClientIDFromPlist() -> String? {
        guard
            let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
            let data = NSDictionary(contentsOfFile: path)
        else {
            return nil
        }
        return data["CLIENT_ID"] as? String
    }

    private func clientIDFromReversedClientID() -> String? {
        guard
            let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
            let data = NSDictionary(contentsOfFile: path),
            let reversed = data["REVERSED_CLIENT_ID"] as? String
        else {
            return nil
        }

        let components = reversed.split(separator: ".")
        guard components.count >= 4 else { return nil }
        return components.reversed().joined(separator: ".")
    }
}
