import SwiftUI
import UIKit
import PhotosUI

struct ProfileView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @EnvironmentObject private var authVM: AuthViewModel
    @Environment(\.openURL) private var openURL
    @State private var selectedDoctorPhotoItem: PhotosPickerItem?
    @State private var showPlanSheet = false
    @State private var showClinicEditorSheet = false
    @State private var showingNotifications = false
    @State private var showActionAlert = false
    @State private var actionAlertMessage = ""

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [CVTheme.backgroundAlt, CVTheme.background, Color.white],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    profileHeader
                    heroCard
                    quickActionsCard
                    clinicInfoCard
                    planCard

                    Button(role: .destructive) {
                        authVM.signOut()
                    } label: {
                        Text("Sign Out")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(CVTheme.warning.opacity(0.5), lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPlanSheet) {
            PlanSelectorSheet(selectedPlan: clinicVM.profile.plan)
                .environmentObject(clinicVM)
        }
        .sheet(isPresented: $showClinicEditorSheet) {
            ClinicDetailsEditorSheet(profile: clinicVM.profile)
                .environmentObject(clinicVM)
        }
        .sheet(isPresented: $showingNotifications) {
            ClinicNotificationsSheet()
                .environmentObject(clinicVM)
        }
        .alert("Profile", isPresented: $showActionAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionAlertMessage)
        }
        .refreshable {
            await clinicVM.refreshDashboard()
        }
        .onChange(of: selectedDoctorPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await clinicVM.updateDoctorAvatar(data)
                }
            }
        }
    }

    private var profileHeader: some View {
        HStack {
            Image(systemName: "bell")
                .opacity(0)
                .frame(width: 24, height: 24)
            Spacer()
            Text("Profile")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .offset(x: 5)
            Spacer()
            Button {
                showingNotifications = true
            } label: {
                Image(systemName: "bell")
                    .foregroundStyle(CVTheme.secondaryText)
                    .frame(width: 24, height: 24)
                    .overlay(alignment: .topTrailing) {
                        if clinicVM.unreadNotificationsCount > 0 {
                            Circle()
                                .fill(CVTheme.warning)
                                .frame(width: 8, height: 8)
                                .offset(x: 3, y: -1)
                        }
                    }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }

    private var heroCard: some View {
        CVCard {
            VStack(spacing: 10) {
                AvatarCircleView(
                    base64: clinicVM.profile.avatarBase64,
                    imageData: nil,
                    name: clinicVM.profile.fullName,
                    size: 94
                )

                Text(clinicVM.profile.fullName)
                    .font(.title2.weight(.bold))
                Text(clinicVM.profile.clinicName)
                    .font(.subheadline)
                    .foregroundStyle(CVTheme.secondaryText)

                if !clinicVM.profile.clinicDescription.isEmpty {
                    Text(clinicVM.profile.clinicDescription)
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }

                HStack(spacing: 8) {
                    StatPill(title: clinicVM.profile.specialty.title)
                    StatPill(title: "\(clinicVM.profile.plan.title) Plan")
                    StatPill(title: "\(clinicVM.activeAccessCount) Channels")
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var quickActionsCard: some View {
        CVCard {
            VStack(spacing: 10) {
                PhotosPicker(selection: $selectedDoctorPhotoItem, matching: .images) {
                    Label("Change Profile Photo", systemImage: "camera.fill")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(CVTheme.primaryDeep)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                HStack(spacing: 10) {
                    Button {
                        callClinic()
                    } label: {
                        quickButton("Call Clinic", icon: "phone.fill")
                    }
                    .buttonStyle(.plain)

                    Button {
                        openClinicInMaps()
                    } label: {
                        quickButton("Open Map", icon: "map.fill")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var clinicInfoCard: some View {
        CVCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Clinic Details")
                        .font(.title3.weight(.bold))
                    Spacer()
                    Button {
                        showClinicEditorSheet = true
                    } label: {
                        Text("Edit Clinic Details")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(CVTheme.primaryDeep)
                    }
                }

                VStack(alignment: .leading, spacing: 9) {
                    infoRow(label: "Description", value: clinicVM.profile.clinicDescription.isEmpty ? "No description yet." : clinicVM.profile.clinicDescription)
                    infoRow(label: "Phone", value: clinicVM.profile.clinicPhone.isEmpty ? "No clinic phone added." : clinicVM.profile.clinicPhone)
                    infoRow(label: "Address", value: clinicVM.profile.clinicAddress.isEmpty ? "No address added." : clinicVM.profile.clinicAddress)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.7), lineWidth: 1)
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var planCard: some View {
        CVCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Plan & Billing")
                        .font(.title3.weight(.bold))
                    Spacer()
                    Button("Manage Plan") {
                        showPlanSheet = true
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(CVTheme.primaryDeep)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Current")
                            .font(.caption)
                            .foregroundStyle(CVTheme.secondaryText)
                        Text("\(clinicVM.profile.plan.title) • $\(clinicVM.profile.plan.monthlyPriceUSD) USD")
                            .font(.headline.weight(.semibold))
                        Text(clinicVM.profile.plan.freeTrialDescription)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CVTheme.success)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("Usage")
                            .font(.caption)
                            .foregroundStyle(CVTheme.secondaryText)
                        Text(clinicVM.planUsageText)
                            .font(.subheadline.weight(.semibold))
                    }
                }

                HStack {
                    profileFinanceTile("Pending", value: "\(clinicVM.pendingPaymentsCount)")
                    Spacer()
                    profileFinanceTile("Revenue", value: clinicVM.todayRevenue.formatted(.currency(code: "MXN")))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func quickButton(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(title)
        }
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
        )
    }

    private func profileFinanceTile(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
            Text(value)
                .font(.subheadline.weight(.semibold))
        }
    }

    private func callClinic() {
        let cleaned = clinicVM.profile.clinicPhone.filter { "0123456789+".contains($0) }
        guard cleaned.count >= 7, let url = URL(string: "tel://\(cleaned)") else {
            actionAlertMessage = "Add a valid clinic phone number first."
            showActionAlert = true
            return
        }

        #if targetEnvironment(simulator)
        actionAlertMessage = "Phone calls are not available in the iOS Simulator."
        showActionAlert = true
        #else
        openURL(url)
        #endif
    }

    private func openClinicInMaps() {
        let queryBase = clinicVM.profile.clinicAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? clinicVM.profile.clinicName
            : clinicVM.profile.clinicAddress

        guard
            let escapedQuery = queryBase.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let url = URL(string: "http://maps.apple.com/?q=\(escapedQuery)")
        else {
            actionAlertMessage = "Add a valid clinic address first."
            showActionAlert = true
            return
        }

        openURL(url)
    }

    private func infoRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .foregroundStyle(CVTheme.text)
        }
    }
}

private struct StatPill: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(CVTheme.cardBlue)
            .foregroundStyle(CVTheme.primaryDeep)
            .clipShape(Capsule())
    }
}

private enum PlanPaymentMethod: String, CaseIterable, Identifiable {
    case applePay
    case card

    var id: String { rawValue }

    var title: String {
        switch self {
        case .applePay:
            return "Apple Pay"
        case .card:
            return "Credit / Debit Card"
        }
    }

    var subtitle: String {
        switch self {
        case .applePay:
            return "Secure one-tap checkout"
        case .card:
            return "Pay with Visa, Mastercard, or Amex"
        }
    }

    var symbol: String {
        switch self {
        case .applePay:
            return "applelogo"
        case .card:
            return "creditcard.fill"
        }
    }
}

private struct PlanSelectorSheet: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    let selectedPlan: CarePlan
    @Environment(\.dismiss) private var dismiss

    @State private var checkoutPlan: CarePlan?
    @State private var selectedMethod: PlanPaymentMethod = .applePay
    @State private var cardHolderName = ""
    @State private var cardNumber = ""
    @State private var cardExpiry = ""
    @State private var cardCVC = ""
    @State private var isProcessingPayment = false
    @State private var checkoutError = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(CarePlan.allCases) { plan in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(plan.title)
                                .font(.headline)
                                .foregroundStyle(CVTheme.text)
                            Text(plan.subtitle)
                                .font(.subheadline)
                                .foregroundStyle(CVTheme.secondaryText)
                            Text(plan.limitDescription)
                                .font(.caption)
                                .foregroundStyle(CVTheme.secondaryText)
                            Text("$\(plan.monthlyPriceUSD) USD / month")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CVTheme.primaryDeep)
                            Text(plan.freeTrialDescription)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(CVTheme.success)
                        }
                        Spacer()
                        if plan == selectedPlan {
                            StatusChip(text: "Current", style: .success)
                        } else {
                            Button("Checkout") {
                                checkoutPlan = plan
                                selectedMethod = .applePay
                                cardHolderName = ""
                                cardNumber = ""
                                cardExpiry = ""
                                cardCVC = ""
                                checkoutError = ""
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(CVTheme.primaryDeep)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Choose Plan")
            .sheet(item: $checkoutPlan) { plan in
                planCheckoutView(for: plan)
                    .presentationDetents([.large])
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func planCheckoutView(for plan: CarePlan) -> some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    CVCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Plan Summary")
                                .font(.headline.weight(.bold))
                            Text(plan.title)
                                .font(.title3.weight(.bold))
                            Text(plan.limitDescription)
                                .font(.subheadline)
                                .foregroundStyle(CVTheme.secondaryText)
                            Text("Amount due: $\(plan.monthlyPriceUSD) USD")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(CVTheme.primaryDeep)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    CVCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Payment Method")
                                .font(.headline.weight(.bold))

                            ForEach(PlanPaymentMethod.allCases) { method in
                                Button {
                                    selectedMethod = method
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: method.symbol)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(CVTheme.primaryDeep)
                                            .frame(width: 24)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(method.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(CVTheme.text)
                                            Text(method.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(CVTheme.secondaryText)
                                        }
                                        Spacer()
                                        Image(systemName: selectedMethod == method ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(selectedMethod == method ? CVTheme.primaryDeep : CVTheme.border)
                                    }
                                    .padding(.vertical, 8)
                                }
                                .buttonStyle(.plain)
                            }

                            if selectedMethod == .card {
                                VStack(spacing: 9) {
                                    TextField("Cardholder name", text: $cardHolderName)
                                        .textInputAutocapitalization(.words)
                                    TextField("Card number", text: $cardNumber)
                                        .keyboardType(.numberPad)
                                    HStack(spacing: 8) {
                                        TextField("MM/YY", text: $cardExpiry)
                                            .keyboardType(.numbersAndPunctuation)
                                        TextField("CVC", text: $cardCVC)
                                            .keyboardType(.numberPad)
                                    }
                                }
                                .padding(10)
                                .background(Color.white.opacity(0.85))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if !checkoutError.isEmpty {
                        Text(checkoutError)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CVTheme.warning)
                    }

                    Button {
                        Task { await completeCheckout(for: plan) }
                    } label: {
                        HStack(spacing: 8) {
                            if isProcessingPayment {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "lock.fill")
                            }
                            Text(isProcessingPayment ? "Processing..." : "Pay $\(plan.monthlyPriceUSD) USD and Activate")
                                .font(.headline.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .foregroundStyle(.white)
                        .background(CVTheme.primaryDeep)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isProcessingPayment)
                }
                .padding(16)
            }
            .background(CVTheme.background.ignoresSafeArea())
            .navigationTitle("Complete Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        checkoutPlan = nil
                    }
                }
            }
        }
    }

    private func completeCheckout(for plan: CarePlan) async {
        if selectedMethod == .card {
            let digitsOnlyCard = cardNumber.filter(\.isNumber)
            let digitsOnlyCVC = cardCVC.filter(\.isNumber)
            let trimmedName = cardHolderName.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedExpiry = cardExpiry.trimmingCharacters(in: .whitespacesAndNewlines)

            guard !trimmedName.isEmpty else {
                checkoutError = "Enter the cardholder name."
                return
            }

            guard digitsOnlyCard.count >= 12 && digitsOnlyCard.count <= 19 else {
                checkoutError = "Enter a valid card number."
                return
            }

            guard trimmedExpiry.count >= 4 else {
                checkoutError = "Enter expiry as MM/YY."
                return
            }

            guard digitsOnlyCVC.count >= 3 && digitsOnlyCVC.count <= 4 else {
                checkoutError = "Enter a valid CVC."
                return
            }
        }

        checkoutError = ""
        isProcessingPayment = true

        let digitsOnlyCard = cardNumber.filter(\.isNumber)
        let last4 = selectedMethod == .card ? String(digitsOnlyCard.suffix(4)) : nil
        let methodLabel: String = {
            switch selectedMethod {
            case .applePay:
                return "Apple Pay"
            case .card:
                return "Card"
            }
        }()

        let success = await clinicVM.purchasePlan(
            plan,
            paymentMethodLabel: methodLabel,
            cardLast4: last4
        )

        isProcessingPayment = false
        if success {
            checkoutPlan = nil
            dismiss()
        } else {
            checkoutError = clinicVM.errorMessage.isEmpty ? "Payment failed. Try again." : clinicVM.errorMessage
        }
    }
}

private struct ClinicDetailsEditorSheet: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var descriptionText: String
    @State private var phoneText: String
    @State private var addressText: String

    init(profile: DoctorProfile) {
        _descriptionText = State(initialValue: profile.clinicDescription)
        _phoneText = State(initialValue: profile.clinicPhone)
        _addressText = State(initialValue: profile.clinicAddress)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Clinic Description") {
                    TextEditor(text: $descriptionText)
                        .frame(minHeight: 100)
                }

                Section("Contact") {
                    TextField("Clinic phone", text: $phoneText)
                        .keyboardType(.phonePad)
                    TextField("Clinic address", text: $addressText)
                }

                Section {
                    Button("Save") {
                        Task {
                            await clinicVM.updateClinicProfile(
                                description: descriptionText,
                                phone: phoneText,
                                address: addressText
                            )
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
            .navigationTitle("Edit Clinic Details")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct ClinicNotificationsSheet: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack {
                    Text(clinicVM.notificationsPermissionGranted ? "Reminders enabled" : "Reminders off")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(clinicVM.notificationsPermissionGranted ? CVTheme.success : CVTheme.warning)
                    Spacer()
                    Button(clinicVM.notificationsPermissionGranted ? "Refresh" : "Enable Reminders") {
                        if clinicVM.notificationsPermissionGranted {
                            Task { await clinicVM.refreshDashboard() }
                        } else {
                            clinicVM.requestReminderPermissionFromUI()
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CVTheme.primaryDeep)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                if clinicVM.notifications.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "bell.slash")
                            .font(.title2)
                            .foregroundStyle(CVTheme.secondaryText)
                        Text("No notifications right now.")
                            .font(.subheadline)
                            .foregroundStyle(CVTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(clinicVM.notifications) { item in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: item.symbol)
                                    .foregroundStyle(CVTheme.primaryDeep)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                    Text(item.message)
                                        .font(.subheadline)
                                        .foregroundStyle(CVTheme.secondaryText)
                                    Text(item.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(CVTheme.secondaryText)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Notifications")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
