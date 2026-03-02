import SwiftUI

enum AppPortalMode: String, CaseIterable, Identifiable {
    case clinic
    case patient

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clinic:
            return "Clinic"
        case .patient:
            return "Patient"
        }
    }
}

enum CareViaExternalLinks {
    static let appStoreDownload = "https://apps.apple.com/us/search?term=CareVia"
}

struct RootView: View {
    @StateObject private var authVM = AuthViewModel()
    @StateObject private var clinicVM = ClinicViewModel()
    @StateObject private var patientVM = PatientPortalViewModel()
    @State private var portalMode: AppPortalMode = .clinic

    var body: some View {
        Group {
            if portalMode == .clinic {
                if authVM.isAuthenticated {
                    MainTabView()
                        .environmentObject(authVM)
                        .environmentObject(clinicVM)
                } else {
                    LoginView(portalMode: $portalMode)
                        .environmentObject(authVM)
                }
            } else {
                PatientPortalRootView(portalMode: $portalMode)
                    .environmentObject(patientVM)
            }
        }
        .preferredColorScheme(.light)
        .task(id: "\(portalMode.rawValue)-\(authVM.currentDoctorID ?? "signed-out")") {
            guard portalMode == .clinic, authVM.isAuthenticated, let doctorId = authVM.currentDoctorID else {
                clinicVM.endSession()
                return
            }

            await clinicVM.beginSession(
                doctorId: doctorId,
                doctorName: authVM.doctorDisplayName,
                clinicName: authVM.clinicDisplayName,
                specialty: authVM.specialty
            )
        }
        .onChange(of: authVM.isAuthenticated) { _, authenticated in
            if portalMode == .clinic && !authenticated {
                clinicVM.endSession()
            }
        }
        .onChange(of: portalMode) { _, mode in
            if mode == .clinic {
                patientVM.disconnect()
            } else {
                clinicVM.endSession()
            }
        }
    }
}
