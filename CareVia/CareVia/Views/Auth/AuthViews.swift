import SwiftUI
import UIKit
import PhotosUI

struct LoginView: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @Binding var portalMode: AppPortalMode
    @State private var showSignUp = false

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    LinearGradient(
                        colors: [CVTheme.primaryDeep, CVTheme.primaryDark, CVTheme.backgroundAlt],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()

                    VStack(spacing: 14) {
                        Spacer(minLength: 20)
                        Group {
                            if UIImage(named: "carevia_mark") != nil {
                                Image("carevia_mark")
                                    .resizable()
                                    .scaledToFit()
                            } else {
                                Image(systemName: "cross.case.fill")
                                    .resizable()
                                    .scaledToFit()
                                    .foregroundStyle(Color.white)
                                    .padding(22)
                            }
                        }
                        .frame(width: 88, height: 88)
                        .background(
                            Circle().fill(Color.white.opacity(0.2))
                                .frame(width: 110, height: 110)
                        )
                        Text("Secure access for clinics and patients")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.9))
                        Spacer(minLength: 12)
                    }
                    .padding(.top, 18)

                    loginPanel(maxHeight: geo.size.height * 0.84)
                }
            }
            .sheet(isPresented: $showSignUp) {
                RegisterView()
                    .environmentObject(authVM)
            }
        }
    }

    private func loginPanel(maxHeight: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Spacer()
                    Group {
                        if UIImage(named: "carevia_mark") != nil {
                            Image("carevia_mark")
                                .resizable()
                                .scaledToFit()
                        } else {
                            Image(systemName: "cross.case.fill")
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(CVTheme.primaryDeep)
                        }
                    }
                    .frame(width: 70, height: 70)
                    .padding(.bottom, 2)
                    Spacer()
                }

                Text("Login")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(CVTheme.text)

                portalSelector

                if !authVM.errorMessage.isEmpty {
                    Text(authVM.errorMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(CVTheme.warning)
                }

                Button {
                    Task { await authVM.signInWithGoogle() }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "g.circle.fill")
                            .font(.title3)
                        Text("Continue with Google")
                            .fontWeight(.semibold)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .foregroundStyle(.white)
                    .background(CVTheme.primaryDeep)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(authVM.isLoading)

                Text("or sign in with email")
                    .font(.caption)
                    .foregroundStyle(CVTheme.secondaryText)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Email")
                        .font(.caption)
                        .foregroundStyle(CVTheme.secondaryText)

                    HStack(spacing: 8) {
                        TextField("", text: $authVM.email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled(true)

                        if authVM.canUseBiometricSignIn {
                            Button {
                                Task { await authVM.signInWithBiometrics() }
                            } label: {
                                Image(systemName: "faceid")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(CVTheme.primaryDeep)
                                    .frame(width: 34, height: 34)
                                    .background(CVTheme.cardBlue)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .disabled(authVM.isLoading)
                            .accessibilityLabel(authVM.biometricButtonTitle)
                        }
                    }
                    .padding(.vertical, 4)

                    Rectangle()
                        .fill(CVTheme.border)
                        .frame(height: 1)
                }

                CVLineSecureInputField(title: "Password", text: $authVM.password)

                CVPrimaryButton(title: authVM.isLoading ? "Signing in..." : "Sign In") {
                    Task { await authVM.signIn() }
                }
                .disabled(authVM.isLoading)

                Button {
                    showSignUp = true
                } label: {
                    Text("Create Account")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(CVTheme.primaryDeep)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 28)
        }
        .background(Color.white)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
        .frame(maxHeight: maxHeight)
    }

    private var portalSelector: some View {
        HStack(spacing: 8) {
            ForEach(AppPortalMode.allCases) { mode in
                Button {
                    if mode == .patient {
                        portalMode = .patient
                    } else {
                        portalMode = .clinic
                    }
                } label: {
                    Text(mode.title)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(portalMode == mode ? .white : CVTheme.primaryDeep)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(portalMode == mode ? CVTheme.primaryDeep : CVTheme.cardBlue)
                        .clipShape(Capsule())
                }
            }
        }
    }
}

struct RegisterView: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedAvatarItem: PhotosPickerItem?

    private var sortedSpecialties: [CareSpecialty] {
        CareSpecialty.allCases.sorted { $0.title < $1.title }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Spacer()
                        PhotosPicker(selection: $selectedAvatarItem, matching: .images) {
                            VStack(spacing: 8) {
                                AvatarCircleView(
                                    base64: nil,
                                    imageData: authVM.registerAvatarData,
                                    name: authVM.registerFullName.isEmpty ? "Doctor" : authVM.registerFullName,
                                    size: 92
                                )
                                Text("Add Profile Photo")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(CVTheme.primaryDeep)
                            }
                        }
                        Spacer()
                    }
                    .padding(.bottom, 2)

                    Text("Create Clinic Account")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    CVInputField(title: "Full Name", text: $authVM.registerFullName)
                    CVInputField(title: "Clinic Name", text: $authVM.registerClinicName)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Specialty")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CVTheme.secondaryText)
                        Picker("Specialty", selection: $authVM.registerSpecialty) {
                            ForEach(sortedSpecialties) { specialty in
                                Text(specialty.title).tag(specialty)
                            }
                        }
                        .pickerStyle(.menu)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CVTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
                        )
                    }

                    CVInputField(title: "Email", text: $authVM.email, keyboardType: .emailAddress)
                        .textInputAutocapitalization(.never)

                    CVSecureInputField(title: "Password", text: $authVM.password)

                    if !authVM.errorMessage.isEmpty {
                        Text(authVM.errorMessage)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(CVTheme.warning)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    CVPrimaryButton(title: authVM.isLoading ? "Creating..." : "Create Account") {
                        Task {
                            await authVM.createAccount()
                            if authVM.isAuthenticated {
                                dismiss()
                            }
                        }
                    }
                    .disabled(authVM.isLoading)
                }
                .padding(24)
            }
            .background(CVTheme.pageGradient)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onChange(of: selectedAvatarItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    authVM.registerAvatarData = data
                }
            }
        }
    }
}
