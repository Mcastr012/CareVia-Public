import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel

    @State private var homeTab: HomeTab = .overview
    @State private var showingNotifications = false

    private enum HomeTab: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case patients = "Patients"
        case schedule = "Schedule"

        var id: String { rawValue }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [CVTheme.backgroundAlt, CVTheme.background, Color.white],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        Color.clear.frame(height: max(geo.safeAreaInsets.top * 0.08, 0))
                        headerRow
                        headline
                        tabsRow
                        staffCard
                        contentByTab
                        alertsRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 26)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingNotifications) {
            ClinicNotificationsSheet()
                .environmentObject(clinicVM)
        }
        .refreshable {
            await clinicVM.refreshDashboard()
        }
    }

    private var headerRow: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(CVTheme.background.opacity(0.78))
                    Circle()
                        .stroke(CVTheme.border.opacity(0.78), lineWidth: 1)
                    if UIImage(named: "carevia_mark") != nil {
                        Image("carevia_mark")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 20, height: 20)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "cross.case.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(CVTheme.primaryDeep)
                    }
                }
                .frame(width: 30, height: 30)
                Text("CareVia")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(CVTheme.text)
            }
            Spacer()
            Button {
                showingNotifications = true
            } label: {
                Circle()
                    .fill(Color.white)
                    .frame(width: 36, height: 36)
                    .overlay {
                        Image(systemName: "bell.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(CVTheme.secondaryText)
                    }
                    .overlay(alignment: .topTrailing) {
                        if clinicVM.unreadNotificationsCount > 0 {
                            Text("\(min(clinicVM.unreadNotificationsCount, 9))")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 16, height: 16)
                                .background(CVTheme.warning)
                                .clipShape(Circle())
                                .offset(x: 3, y: -3)
                        }
                    }
            }
            .buttonStyle(.plain)
            AvatarCircleView(
                base64: clinicVM.profile.avatarBase64,
                imageData: nil,
                name: clinicVM.profile.fullName,
                size: 36
            )
        }
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Hey \(firstName)!")
                .font(.title3.weight(.medium))
                .foregroundStyle(CVTheme.secondaryText)
            Text(clinicVM.profile.clinicName)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }

    private var tabsRow: some View {
        HStack(spacing: 8) {
            ForEach(HomeTab.allCases) { tab in
                Button {
                    homeTab = tab
                } label: {
                    Text(tab.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(homeTab == tab ? CVTheme.text : Color.white.opacity(0.78))
                        .foregroundStyle(homeTab == tab ? Color.white : CVTheme.text)
                        .clipShape(Capsule())
                }
            }
        }
    }

    private var staffCard: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.92, green: 0.95, blue: 1.0), Color(red: 0.79, green: 0.89, blue: 1.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            VStack(alignment: .leading, spacing: 10) {
                Label("Staff on Duty", systemImage: "circle.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CVTheme.text)
                    .symbolRenderingMode(.monochrome)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 2)

                Spacer(minLength: 0)

                Group {
                    if let data = clinicVM.profile.avatarBase64.flatMap({ Data(base64Encoded: $0) }),
                       let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 188, height: 188)
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.45), lineWidth: 1)
                            )
                    } else {
                        Image(systemName: "stethoscope.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 188, height: 188)
                            .foregroundStyle(CVTheme.primaryDark.opacity(0.7))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .offset(y: -10)
                .padding(.bottom, 38)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            HStack(spacing: 18) {
                homeMetric("Doctors", "1")
                homeMetric("Patients", "\(max(clinicVM.patients.count, 0))")
                homeMetric("Visits", "\(clinicVM.todayAppointmentsCount)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.82))
            .clipShape(Capsule())
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 328)
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: CVTheme.primary.opacity(0.1), radius: 10, x: 0, y: 4)
    }

    @ViewBuilder
    private var contentByTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch homeTab {
            case .overview:
                Text("Today")
                    .font(.headline)
                if clinicVM.upcomingAppointments.isEmpty {
                    Text("No upcoming appointments yet.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                } else {
                    ForEach(clinicVM.upcomingAppointments.prefix(3)) { appt in
                        homeLineItem(
                            title: appt.patientName,
                            subtitle: appt.reason,
                            trailing: appt.date.formatted(date: .omitted, time: .shortened)
                        )
                    }
                }

            case .patients:
                Text("Patients")
                    .font(.headline)
                if clinicVM.patients.isEmpty {
                    Text("No patients yet.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                } else {
                    ForEach(clinicVM.patients.prefix(4)) { patient in
                        homeLineItem(
                            title: patient.name,
                            subtitle: patient.phone,
                            trailing: patient.balance.formatted(.currency(code: "MXN"))
                        )
                    }
                }

            case .schedule:
                Text("Schedule")
                    .font(.headline)
                if clinicVM.appointments.isEmpty {
                    Text("No appointments created yet.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                } else {
                    ForEach(clinicVM.appointments.prefix(4)) { appt in
                        homeLineItem(
                            title: appt.reason,
                            subtitle: appt.patientName,
                            trailing: appt.status.title
                        )
                    }
                }
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CVTheme.border.opacity(0.7), lineWidth: 1)
        )
    }

    private var alertsRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.bubble.fill")
                .foregroundStyle(CVTheme.primaryDeep)
            VStack(alignment: .leading, spacing: 2) {
                Text("Alert")
                    .font(.headline)
                Text("\(clinicVM.pendingPaymentsCount) payments are pending confirmation.")
                    .font(.caption)
                    .foregroundStyle(CVTheme.secondaryText)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.white.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var firstName: String {
        clinicVM.profile.fullName.split(separator: " ").first.map(String.init) ?? "Doctor"
    }

    private func homeMetric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(CVTheme.primaryDeep)
            Text(value)
                .font(.subheadline.weight(.bold))
        }
    }

    private func homeLineItem(title: String, subtitle: String, trailing: String) -> some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(CVTheme.secondaryText)
                }
                Spacer()
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CVTheme.primaryDeep)
            }
            Divider()
        }
    }
}

