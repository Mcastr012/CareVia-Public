import SwiftUI
import UIKit
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins
import AVFoundation

struct PatientPortalRootView: View {
    @Binding var portalMode: AppPortalMode
    @EnvironmentObject private var patientVM: PatientPortalViewModel
    @State private var draftMessage = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    @State private var showQRScanner = false
    @State private var scannerErrorMessage = ""
    @State private var patientTab: PatientPortalTab = .dashboard
    @State private var notificationsEnabled = true
    @State private var creatingPatientAccount = true

    private enum PatientPortalTab: String, CaseIterable, Identifiable {
        case dashboard = "Dashboard"
        case messages = "Messages"
        case settings = "Settings"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .dashboard:
                return "square.grid.2x2.fill"
            case .messages:
                return "message.fill"
            case .settings:
                return "gearshape.fill"
            }
        }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    LinearGradient(
                        colors: [CVTheme.primaryDeep, CVTheme.primaryDark, CVTheme.backgroundAlt],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()

                    if let grant = patientVM.grant {
                        connectedChannelView(grant: grant, maxHeight: geo.size.height * 0.9)
                    } else if patientVM.isPatientAuthenticated {
                        connectChannelView(maxHeight: geo.size.height * 0.82)
                    } else {
                        patientAccountView(maxHeight: geo.size.height * 0.82)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: selectedPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        selectedPhotoData = data
                    }
                }
            }
            .task(id: patientVM.grant?.id ?? "disconnected") {
                if patientVM.grant != nil {
                    await patientVM.refresh()
                } else {
                    creatingPatientAccount = !patientVM.hasStoredPatientAccount
                    patientTab = .dashboard
                    draftMessage = ""
                    selectedPhotoData = nil
                    selectedPhotoItem = nil
                }
            }
            .sheet(isPresented: $showQRScanner) {
                QRCodeScannerSheet { scannedValue in
                    scannerErrorMessage = ""
                    patientVM.accessCodeInput = scannedValue
                    showQRScanner = false
                    Task { await patientVM.connect() }
                } onFail: { message in
                    scannerErrorMessage = message
                }
            }
        }
    }

    private func patientAccountView(maxHeight: CGFloat) -> some View {
        VStack {
            Spacer(minLength: 20)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Spacer()
                        if UIImage(named: "carevia_mark") != nil {
                            Image("carevia_mark")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 78, height: 78)
                        } else {
                            Image(systemName: "cross.case.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(CVTheme.primaryDeep)
                        }
                        Spacer()
                    }

                    Text(creatingPatientAccount ? "Create Patient Account" : "Patient Sign In")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("Create your patient account first. After that, scan the QR code or paste the clinic link to add your doctor.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)

                    if !patientVM.errorMessage.isEmpty {
                        Text(patientVM.errorMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CVTheme.warning)
                    }

                    if !patientVM.bannerMessage.isEmpty {
                        Text(patientVM.bannerMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CVTheme.primaryDeep)
                    }

                    if creatingPatientAccount {
                        CVLineInputField(title: "Full Name", text: $patientVM.authFullName)
                    }

                    CVLineInputField(title: "Email", text: $patientVM.authEmail, keyboardType: .emailAddress)
                    CVLineSecureInputField(title: "Password", text: $patientVM.authPassword)

                    if creatingPatientAccount {
                        CVLineSecureInputField(title: "Confirm Password", text: $patientVM.authConfirmPassword)
                    }

                    CVPrimaryButton(title: creatingPatientAccount ? "Create Account" : "Sign In") {
                        if creatingPatientAccount {
                            patientVM.registerPatientAccount()
                        } else {
                            patientVM.signInPatientAccount()
                        }
                    }

                    if patientVM.hasStoredPatientAccount {
                        Button {
                            creatingPatientAccount.toggle()
                            patientVM.errorMessage = ""
                            patientVM.bannerMessage = ""
                            patientVM.authPassword = ""
                            patientVM.authConfirmPassword = ""
                        } label: {
                            Text(creatingPatientAccount ? "Already have an account? Sign In" : "Need an account? Create one")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(CVTheme.primaryDeep)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 4)
                        }
                    }

                    Button {
                        portalMode = .clinic
                    } label: {
                        Text("I am a Clinic")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(CVTheme.primaryDeep)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
            }
            .background(Color.white)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
            .frame(maxHeight: maxHeight)
        }
    }

    private func connectChannelView(maxHeight: CGFloat) -> some View {
        VStack {
            Spacer(minLength: 20)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Spacer()
                        if UIImage(named: "carevia_mark") != nil {
                            Image("carevia_mark")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 78, height: 78)
                        } else {
                            Image(systemName: "cross.case.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(CVTheme.primaryDeep)
                        }
                        Spacer()
                    }

                    Text("Add Your Doctor")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("Signed in as \(patientVM.patientAccountName). Scan the QR code or paste the secure clinic link to connect your doctor.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)

                    if !patientVM.errorMessage.isEmpty {
                        Text(patientVM.errorMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CVTheme.warning)
                    }

                    if !scannerErrorMessage.isEmpty {
                        Text(scannerErrorMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CVTheme.warning)
                    }

                    if !patientVM.bannerMessage.isEmpty {
                        Text(patientVM.bannerMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CVTheme.primaryDeep)
                    }

                    CVLineInputField(title: "Access Code or Link", text: $patientVM.accessCodeInput)

                    Button {
                        scannerErrorMessage = ""
                        showQRScanner = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "qrcode.viewfinder")
                            Text("Scan QR with Camera")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(CVTheme.primaryDeep)
                        .background(CVTheme.cardBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(CVTheme.border.opacity(0.85), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    CVPrimaryButton(title: patientVM.isLoading ? "Connecting..." : "Open Secure Channel") {
                        Task { await patientVM.connect() }
                    }
                    .disabled(patientVM.isLoading || patientVM.accessCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        patientVM.signOutPatientAccount()
                    } label: {
                        Text("Sign Out Patient Account")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(CVTheme.primaryDeep)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 2)
                    }

                    Button {
                        portalMode = .clinic
                    } label: {
                        Text("I am a Clinic")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(CVTheme.primaryDeep)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
            }
            .background(Color.white)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
            .frame(maxHeight: maxHeight)
        }
    }

    private func connectedChannelView(grant: PatientAccessGrant, maxHeight: CGFloat) -> some View {
        VStack(spacing: 10) {
            Color.clear.frame(height: 6)

            HStack {
                Button {
                    patientVM.disconnect()
                    portalMode = .clinic
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "building.2.fill")
                        Text("Clinic")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                }

                Spacer()

                Text("Patient Portal")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                Spacer()

                Button {
                    patientVM.disconnect()
                } label: {
                    Text("Close")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 18)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Code: \(grant.accessCode)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CVTheme.primaryDeep)
                    Spacer()
                    StatusChip(text: grant.isCurrentlyActive ? "Active" : "Expired", style: grant.isCurrentlyActive ? .success : .warning)
                }
                Text("Expires \(grant.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(CVTheme.secondaryText)
                if !patientVM.bannerMessage.isEmpty {
                    Text(patientVM.bannerMessage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CVTheme.primaryDeep)
                }
            }
            .padding(12)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 14)

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ForEach(PatientPortalTab.allCases) { tab in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                patientTab = tab
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tab.icon)
                                Text(tab.rawValue)
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(patientTab == tab ? .white : CVTheme.primaryDeep)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(patientTab == tab ? CVTheme.primaryDeep : CVTheme.cardBlue)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 10)

                Group {
                    switch patientTab {
                    case .dashboard:
                        patientDashboardTab(grant: grant, maxHeight: maxHeight)
                    case .messages:
                        patientMessagesTab(grant: grant, maxHeight: maxHeight)
                    case .settings:
                        patientSettingsTab(grant: grant, maxHeight: maxHeight)
                    }
                }
            }
            .background(Color.white)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
            .frame(maxHeight: maxHeight, alignment: .top)
        }
    }

    private func patientDashboardTab(grant: PatientAccessGrant, maxHeight: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Welcome, \(resolvedPatientName)")
                        .font(.title3.weight(.bold))
                    Text(grant.consultationSummary)
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [CVTheme.cardBlue, Color.white],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.75), lineWidth: 1)
                )

                HStack(spacing: 10) {
                    patientMetricCard(title: "Messages", value: "\(patientVM.messages.count)", icon: "message.fill")
                    patientMetricCard(title: "Clinic Replies", value: "\(clinicReplyCount)", icon: "stethoscope")
                    patientMetricCard(title: "Days Left", value: "\(daysRemaining)", icon: "calendar")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Actions")
                        .font(.headline)
                    HStack(spacing: 8) {
                        Button {
                            Task { await patientVM.refresh() }
                        } label: {
                            Label("Refresh", systemImage: "arrow.clockwise")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .foregroundStyle(CVTheme.primaryDeep)
                                .background(CVTheme.cardBlue)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            patientTab = .messages
                        } label: {
                            Label("Message", systemImage: "paperplane.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .foregroundStyle(.white)
                                .background(CVTheme.primaryDeep)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Access Details")
                        .font(.headline)
                    Text("Link")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CVTheme.secondaryText)
                    Text(grant.shareLink)
                        .font(.caption)
                        .foregroundStyle(CVTheme.primaryDeep)
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        Button("Copy Code") {
                            UIPasteboard.general.string = grant.accessCode
                            patientVM.bannerMessage = "Access code copied."
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CVTheme.primaryDeep)

                        Button("Copy Link") {
                            UIPasteboard.general.string = grant.shareLink
                            patientVM.bannerMessage = "Secure link copied."
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CVTheme.primaryDeep)
                    }
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.75), lineWidth: 1)
                )
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .frame(maxHeight: maxHeight * 0.78, alignment: .top)
    }

    private func patientMessagesTab(grant: PatientAccessGrant, maxHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 10) {
                    if patientVM.messages.isEmpty {
                        Text("No messages yet. Start the conversation with your clinic.")
                            .font(.subheadline)
                            .foregroundStyle(CVTheme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.top, 10)
                    } else {
                        ForEach(patientVM.messages) { message in
                            MessageBubble(message: message)
                                .padding(.horizontal, 14)
                        }
                    }
                }
                .padding(.vertical, 10)
            }

            if grant.isCurrentlyActive {
                if let selectedPhotoData, let selectedImage = UIImage(data: selectedPhotoData) {
                    HStack {
                        Image(uiImage: selectedImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Text("Photo ready")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Button {
                            self.selectedPhotoData = nil
                            self.selectedPhotoItem = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(CVTheme.secondaryText)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(CVTheme.cardBlue)
                }

                HStack(spacing: 8) {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(CVTheme.primaryDeep)
                    }

                    TextField("Type message...", text: $draftMessage, axis: .vertical)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(CVTheme.border.opacity(0.85), lineWidth: 1)
                        )

                    ChatComposerButton(icon: "paperplane.fill") {
                        let text = draftMessage
                        let imageData = selectedPhotoData
                        draftMessage = ""
                        selectedPhotoData = nil
                        selectedPhotoItem = nil
                        Task {
                            await patientVM.sendPatientMessage(text: text, imageData: imageData)
                        }
                    }
                    .disabled(draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedPhotoData == nil)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.95))
            } else {
                Text("This secure channel has expired. Ask your clinic for a new code.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CVTheme.warning)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.95))
            }
        }
        .frame(maxHeight: maxHeight * 0.78, alignment: .top)
    }

    private func patientSettingsTab(grant: PatientAccessGrant, maxHeight: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Profile")
                        .font(.headline)
                    CVLineInputField(title: "Display Name", text: $patientVM.patientDisplayName)
                    Button("Save Name") {
                        let cleaned = patientVM.patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
                        patientVM.patientDisplayName = cleaned
                        if !cleaned.isEmpty {
                            patientVM.bannerMessage = "Display name updated."
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CVTheme.primaryDeep)
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.75), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text("Preferences")
                        .font(.headline)
                    Toggle("Receive reminders and updates", isOn: $notificationsEnabled)
                        .tint(CVTheme.primaryDeep)
                    Text(notificationsEnabled ? "Notifications are enabled on this device." : "Notifications are off for this device.")
                        .font(.caption)
                        .foregroundStyle(CVTheme.secondaryText)
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.75), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text("Security")
                        .font(.headline)
                    Text("Access code: \(grant.accessCode)")
                        .font(.subheadline.weight(.semibold))
                    Text("Window ends \(grant.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(CVTheme.secondaryText)
                    Button("Copy Secure Link") {
                        UIPasteboard.general.string = grant.shareLink
                        patientVM.bannerMessage = "Secure link copied."
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CVTheme.primaryDeep)
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.75), lineWidth: 1)
                )

                Button(role: .destructive) {
                    patientVM.disconnect()
                } label: {
                    Text("Disconnect Patient Session")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .frame(maxHeight: maxHeight * 0.78, alignment: .top)
    }

    private func patientMetricCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .foregroundStyle(CVTheme.primaryDeep)
            Text(value)
                .font(.headline.weight(.bold))
            Text(title)
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(CVTheme.cardBlue)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var clinicReplyCount: Int {
        patientVM.messages.filter { $0.senderRole == .clinic }.count
    }

    private var daysRemaining: Int {
        guard let grant = patientVM.grant else { return 0 }
        return max(0, Calendar.current.dateComponents([.day], from: .now, to: grant.expiresAt).day ?? 0)
    }

    private var resolvedPatientName: String {
        let entered = patientVM.patientDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !entered.isEmpty { return entered }
        return patientVM.grant?.patientName ?? "Patient"
    }
}

