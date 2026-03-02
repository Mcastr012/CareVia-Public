import Foundation
import LocalAuthentication
import Security

struct StoredCredentials {
    let email: String
    let password: String
}

final class CredentialStore {
    private let service = "com.marcocastro.CareVia.auth"
    private let account = "doctor-login"

    func save(email: String, password: String) {
        let payload = "\(email)\n\(password)"
        guard let data = payload.data(using: .utf8) else { return }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        SecItemDelete(query as CFDictionary)

        let createQuery: [String: Any] = query.merging(
            [kSecValueData as String: data],
            uniquingKeysWith: { _, new in new }
        )
        SecItemAdd(createQuery as CFDictionary, nil)
    }

    func load() -> StoredCredentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnData as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        guard let payload = String(data: data, encoding: .utf8) else { return nil }

        let parts = payload.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { return nil }
        return StoredCredentials(email: parts[0], password: parts[1])
    }
}

final class BiometricAuthService {
    enum BiometricError: Error {
        case unavailable
        case failed
        case cancelled

        var userMessage: String {
            switch self {
            case .unavailable:
                return "Face ID is unavailable."
            case .failed:
                return "Face ID verification failed. Try again."
            case .cancelled:
                return "Face ID sign in was cancelled."
            }
        }
    }

    var isAvailable: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    var buttonTitle: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID:
            return "Sign In with Face ID"
        case .touchID:
            return "Sign In with Touch ID"
        default:
            return "Sign In with Biometrics"
        }
    }

    func authenticate(reason: String) async throws {
        let context = LAContext()
        context.localizedFallbackTitle = "Use Passcode"

        var canEvaluateError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &canEvaluateError) else {
            throw BiometricError.unavailable
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, error in
                DispatchQueue.main.async {
                    if success {
                        continuation.resume(returning: ())
                        return
                    }

                    if let laError = error as? LAError, laError.code == .userCancel || laError.code == .appCancel {
                        continuation.resume(throwing: BiometricError.cancelled)
                    } else {
                        continuation.resume(throwing: BiometricError.failed)
                    }
                }
            }
        }
    }
}

