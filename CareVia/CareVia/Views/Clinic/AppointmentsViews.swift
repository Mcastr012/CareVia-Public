import SwiftUI

struct AppointmentsView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @Environment(\.openURL) private var openURL

    private struct ActiveConversation: Identifiable {
        let id: String
    }

    @State private var showingAddAppointment = false
    @State private var searchText = ""
    @State private var showUpcomingOnly = false
    @State private var activeConversation: ActiveConversation?
    @State private var showActionAlert = false
    @State private var actionAlertMessage = ""
    @State private var rescheduleAppointment: AppointmentRecord?

    private var filteredAppointments: [AppointmentRecord] {
        let all = clinicVM.appointments
            .sorted { $0.date < $1.date }

        let scoped = showUpcomingOnly ? all.filter { $0.date >= .now } : all
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return scoped
        }
        return scoped.filter {
            $0.patientName.localizedCaseInsensitiveContains(searchText)
            || $0.reason.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                LinearGradient(
                    colors: [CVTheme.primaryDeep, CVTheme.primaryDark, CVTheme.primary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    Color.clear.frame(height: max(geo.safeAreaInsets.top - 6, 0))
                    topHeader
                    contentSheet
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingAddAppointment) {
            AddAppointmentSheet()
                .environmentObject(clinicVM)
        }
        .sheet(item: $activeConversation) { conversation in
            NavigationStack {
                ConversationView(grantId: conversation.id)
                    .environmentObject(clinicVM)
            }
        }
        .sheet(item: $rescheduleAppointment) { appointment in
            RescheduleAppointmentSheet(appointment: appointment) { newDate in
                Task {
                    let success = await clinicVM.rescheduleAppointment(appointment.id, to: newDate)
                    if !success {
                        actionAlertMessage = clinicVM.errorMessage.isEmpty
                            ? "Could not reschedule appointment."
                            : clinicVM.errorMessage
                        showActionAlert = true
                    }
                }
            }
        }
        .alert("Action unavailable", isPresented: $showActionAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionAlertMessage)
        }
    }

    private var topHeader: some View {
        HStack {
            Text("Appointments")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            Button {
                showingAddAppointment = true
            } label: {
                Image(systemName: "plus")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(CVTheme.primaryDeep)
                    .frame(width: 38, height: 38)
                    .background(Color.white)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private var contentSheet: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                searchRow
                filterRow

                ForEach(filteredAppointments) { appointment in
                    AppointmentCardView(
                        appointment: appointment,
                        onMessageTap: { handleMessageTap(for: appointment) },
                        onCallTap: { handleCallTap(for: appointment) },
                        onRescheduleTap: { rescheduleAppointment = appointment }
                    )
                }

                if filteredAppointments.isEmpty {
                    Text("No appointments yet. Tap + to schedule one.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 26)
        }
        .refreshable {
            await clinicVM.refreshDashboard()
        }
        .background(Color.white)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
    }

    private var searchRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(CVTheme.secondaryText)
                TextField("Search appointment", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(CVTheme.cardBlue)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
            )

            Button {
                showUpcomingOnly.toggle()
            } label: {
                Image(systemName: showUpcomingOnly ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    .font(.system(size: 24))
                    .foregroundStyle(CVTheme.primaryDeep)
                    .frame(width: 42, height: 42)
                    .background(CVTheme.cardBlue)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            appointmentFilterPill("All", selected: !showUpcomingOnly) {
                showUpcomingOnly = false
            }
            appointmentFilterPill("Upcoming", selected: showUpcomingOnly) {
                showUpcomingOnly = true
            }
        }
    }

    private func appointmentFilterPill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(selected ? CVTheme.primaryDeep : CVTheme.cardBlue)
                .foregroundStyle(selected ? .white : CVTheme.primaryDeep)
                .clipShape(Capsule())
        }
    }

    private func handleMessageTap(for appointment: AppointmentRecord) {
        guard let patient = clinicVM.patients.first(where: { $0.id == appointment.patientId }) else {
            actionAlertMessage = "Patient record not found for this appointment."
            showActionAlert = true
            return
        }

        if let existingGrant = clinicVM.activeGrantForPatient(patient.id) {
            activeConversation = ActiveConversation(id: existingGrant.id)
            return
        }

        Task {
            if let newGrant = await clinicVM.grantAccess(
                to: patient,
                days: 3,
                summary: "Appointment follow-up: \(appointment.reason)"
            ) {
                activeConversation = ActiveConversation(id: newGrant.id)
            } else {
                actionAlertMessage = clinicVM.errorMessage.isEmpty
                    ? "Unable to open a secure channel right now."
                    : clinicVM.errorMessage
                showActionAlert = true
            }
        }
    }

    private func handleCallTap(for appointment: AppointmentRecord) {
        guard let patient = clinicVM.patients.first(where: { $0.id == appointment.patientId }) else {
            actionAlertMessage = "Patient phone is unavailable."
            showActionAlert = true
            return
        }

        let cleaned = patient.phone.filter { "0123456789+".contains($0) }
        guard cleaned.count >= 7, let url = URL(string: "tel://\(cleaned)") else {
            actionAlertMessage = "This patient does not have a valid phone number."
            showActionAlert = true
            return
        }

        #if targetEnvironment(simulator)
        actionAlertMessage = "Phone calls are not supported in the iOS Simulator."
        showActionAlert = true
        #else
        openURL(url)
        #endif
    }
}

struct AddAppointmentSheet: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPatientId = ""
    @State private var date = Date()
    @State private var reason = ""

    private var selectedPatient: PatientRecord? {
        clinicVM.patients.first(where: { $0.id == selectedPatientId }) ?? clinicVM.patients.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Appointment Details") {
                    if clinicVM.patients.isEmpty {
                        Text("Add a patient first.")
                            .foregroundStyle(CVTheme.secondaryText)
                    } else {
                        Picker("Patient", selection: $selectedPatientId) {
                            ForEach(clinicVM.patients) { patient in
                                Text(patient.name).tag(patient.id)
                            }
                        }
                    }

                    DatePicker("Date & Time", selection: $date)
                    TextField("Reason", text: $reason)
                }

                Section {
                    Button("Schedule Appointment") {
                        guard let patient = selectedPatient else { return }
                        Task {
                            let didSchedule = await clinicVM.addAppointment(
                                for: patient,
                                date: date,
                                reason: reason.isEmpty ? "General follow-up" : reason
                            )
                            if didSchedule {
                                dismiss()
                            }
                        }
                    }
                    .disabled(selectedPatient == nil || clinicVM.patients.isEmpty)
                }
            }
            .navigationTitle("New Appointment")
            .onAppear {
                if selectedPatientId.isEmpty {
                    selectedPatientId = clinicVM.patients.first?.id ?? ""
                }
            }
            .onChange(of: clinicVM.patients.count) { _, _ in
                if selectedPatientId.isEmpty {
                    selectedPatientId = clinicVM.patients.first?.id ?? ""
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

