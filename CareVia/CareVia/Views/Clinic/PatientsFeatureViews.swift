import SwiftUI
import UIKit
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins
import AVFoundation

struct PatientsView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @State private var query = ""
    @State private var showingAddPatient = false

    private var filteredPatients: [PatientRecord] {
        if query.isEmpty { return clinicVM.patients }
        return clinicVM.patients.filter {
            $0.name.localizedCaseInsensitiveContains(query)
            || $0.email.localizedCaseInsensitiveContains(query)
            || $0.phone.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            ForEach(filteredPatients) { patient in
                NavigationLink(destination: PatientProfileView(patientId: patient.id)) {
                    HStack(alignment: .top, spacing: 12) {
                        AvatarCircleView(
                            base64: patient.photoBase64,
                            imageData: nil,
                            name: patient.name,
                            size: 44
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(patient.name)
                                    .font(.headline)
                                Spacer()
                                if let active = clinicVM.activeGrantForPatient(patient.id) {
                                    StatusChip(text: "\(active.accessCode)", style: .info)
                                }
                            }
                                Text(patient.phone)
                                    .font(.subheadline)
                                    .foregroundStyle(CVTheme.secondaryText)
                                if !patient.email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text(patient.email)
                                        .font(.caption)
                                        .foregroundStyle(CVTheme.secondaryText)
                                }

                                HStack {
                                    if let visit = patient.lastVisit {
                                    Text("Last visit: \(visit.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption)
                                        .foregroundStyle(CVTheme.secondaryText)
                                }
                                Spacer()
                                Text(patient.balance.formatted(.currency(code: "MXN")))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(patient.balance > 0 ? CVTheme.warning : CVTheme.success)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search patient name or phone"
        )
        .navigationTitle("Patients")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAddPatient = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddPatient) {
            AddPatientSheet()
                .environmentObject(clinicVM)
        }
        .refreshable {
            await clinicVM.refreshDashboard()
        }
    }
}

struct PatientProfileView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    let patientId: String

    @State private var summary = ""
    @State private var invitePayload: AccessInvitePayload?
    @State private var selectedPatientPhotoItem: PhotosPickerItem?

    private var patient: PatientRecord? {
        clinicVM.patients.first { $0.id == patientId }
    }

    private var grants: [PatientAccessGrant] {
        clinicVM.accessGrants
            .filter { $0.patientId == patientId }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        ScrollView {
            if let patient {
                VStack(alignment: .leading, spacing: 12) {
                    CVCard {
                        HStack(alignment: .top, spacing: 14) {
                            AvatarCircleView(
                                base64: patient.photoBase64,
                                imageData: nil,
                                name: patient.name,
                                size: 78
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                Text(patient.name)
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                Text(patient.phone)
                                    .foregroundStyle(CVTheme.secondaryText)
                                if !patient.email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text(patient.email)
                                        .font(.caption)
                                        .foregroundStyle(CVTheme.secondaryText)
                                }
                                Text("Balance: \(patient.balance.formatted(.currency(code: "MXN")))")
                                    .fontWeight(.semibold)
                                if let birthdate = patient.birthdate {
                                    Text("Birthdate: \(birthdate.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption)
                                        .foregroundStyle(CVTheme.secondaryText)
                                }

                                PhotosPicker(selection: $selectedPatientPhotoItem, matching: .images) {
                                    Label("Update Photo", systemImage: "camera.fill")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(CVTheme.primaryDeep)
                                }
                            }
                        }
                    }

                    CVCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Clinical Notes")
                                .font(.headline)
                            Text(patient.notes)
                                .foregroundStyle(CVTheme.secondaryText)
                        }
                    }

                    CVCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Grant Secure Patient Access")
                                .font(.headline)

                            TextField("Consultation summary (e.g. extraction follow-up)", text: $summary)
                                .padding(12)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            HStack(spacing: 10) {
                                ForEach([AccessDurationPreset.threeDays, .thirtyDays], id: \.id) { preset in
                                    Button(preset.title) {
                                        Task {
                                            if let grant = await clinicVM.grantAccess(to: patient, days: preset.rawValue, summary: summary) {
                                                invitePayload = AccessInvitePayload(
                                                    patientName: patient.name,
                                                    accessCode: grant.accessCode,
                                                    shareLink: grant.shareLink,
                                                    expiresAt: grant.expiresAt
                                                )
                                                summary = ""
                                            }
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(CVTheme.primaryDark)
                                }
                            }

                            Button("Grant 7-Day Access") {
                                Task {
                                    if let grant = await clinicVM.grantAccess(to: patient, days: 7, summary: summary) {
                                        invitePayload = AccessInvitePayload(
                                            patientName: patient.name,
                                            accessCode: grant.accessCode,
                                            shareLink: grant.shareLink,
                                            expiresAt: grant.expiresAt
                                        )
                                        summary = ""
                                    }
                                }
                            }
                            .buttonStyle(.bordered)
                            .foregroundStyle(CVTheme.primaryDark)
                        }
                    }

                    CVCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Access History")
                                .font(.headline)
                            if grants.isEmpty {
                                Text("No access windows created yet.")
                                    .font(.subheadline)
                                    .foregroundStyle(CVTheme.secondaryText)
                            } else {
                                ForEach(grants) { grant in
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(grant.consultationSummary)
                                                .fontWeight(.semibold)
                                            Spacer()
                                            StatusChip(
                                                text: grant.status.title,
                                                style: grant.isCurrentlyActive ? .success : .warning
                                            )
                                        }
                                        Text("Code: \(grant.accessCode)")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(CVTheme.primaryDark)
                                        Text("Expires: \(grant.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption)
                                            .foregroundStyle(CVTheme.secondaryText)

                                        if grant.isCurrentlyActive {
                                            HStack {
                                                NavigationLink("Open Channel") {
                                                    ConversationView(grantId: grant.id)
                                                }
                                                .font(.caption.weight(.semibold))

                                                Spacer()

                                                Button("Invite") {
                                                    invitePayload = AccessInvitePayload(
                                                        patientName: grant.patientName,
                                                        accessCode: grant.accessCode,
                                                        shareLink: grant.shareLink,
                                                        expiresAt: grant.expiresAt
                                                    )
                                                }
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(CVTheme.primaryDeep)

                                                Button("Revoke") {
                                                    Task { await clinicVM.revokeAccess(grantId: grant.id) }
                                                }
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(CVTheme.warning)
                                            }
                                        }
                                    }
                                    .padding(10)
                                    .background(Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                            }
                        }
                    }
                }
                .padding(20)
            } else {
                Text("Patient not found.")
                    .foregroundStyle(CVTheme.secondaryText)
                    .padding()
            }
        }
        .navigationTitle("Patient Profile")
        .sheet(item: $invitePayload) { payload in
            AccessInviteSheet(payload: payload)
        }
        .onChange(of: selectedPatientPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await clinicVM.updatePatientPhoto(patientId: patientId, imageData: data)
                }
            }
        }
    }
}

private struct AccessInvitePayload: Identifiable {
    let id = UUID()
    let patientName: String
    let accessCode: String
    let shareLink: String
    let expiresAt: Date

    var appStoreDownloadLink: String { CareViaExternalLinks.appStoreDownload }

    var shareText: String {
        """
        CareVia secure channel for \(patientName)
        Access code: \(accessCode)
        Link: \(shareLink)
        Download app: \(appStoreDownloadLink)
        Expires: \(expiresAt.formatted(date: .abbreviated, time: .shortened))
        """
    }
}

private struct AccessInviteSheet: View {
    let payload: AccessInvitePayload
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    InviteQRCodeView(value: payload.shareLink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(payload.patientName)
                            .font(.title3.weight(.bold))
                        Text("Access code: \(payload.accessCode)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CVTheme.primaryDeep)
                        Text("Expires \(payload.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(CVTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 10) {
                        Button {
                            UIPasteboard.general.string = payload.accessCode
                        } label: {
                            Text("Copy Code")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(CVTheme.cardBlue)
                                .foregroundStyle(CVTheme.primaryDeep)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Button {
                            UIPasteboard.general.string = payload.shareLink
                        } label: {
                            Text("Copy Link")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(CVTheme.cardBlue)
                                .foregroundStyle(CVTheme.primaryDeep)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }

                    Button {
                        guard let url = URL(string: payload.appStoreDownloadLink) else { return }
                        openURL(url)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.app.fill")
                            Text("Download CareVia App")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(CVTheme.primaryDeep)
                        .background(CVTheme.cardBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    ShareLink(item: payload.shareText) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                            Text("Share Invite")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(CVTheme.primaryDeep)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(18)
            }
            .navigationTitle("Patient Invite")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

private struct InviteQRCodeView: View {
    let value: String

    var body: some View {
        VStack(spacing: 10) {
            if let image = qrImage(from: value) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 210, height: 210)
                    .padding(12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
                    )
            } else {
                Image(systemName: "qrcode")
                    .font(.system(size: 64))
                    .foregroundStyle(CVTheme.secondaryText)
                    .frame(width: 210, height: 210)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }

            Text("Scan to open the secure patient channel")
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
        }
    }

    private func qrImage(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

struct QRCodeScannerSheet: View {
    let onScan: (String) -> Void
    let onFail: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var hasHandledResult = false

    var body: some View {
        NavigationStack {
            ZStack {
                QRCodeCameraView { result in
                    guard !hasHandledResult else { return }
                    switch result {
                    case .success(let code):
                        hasHandledResult = true
                        onScan(code)
                        dismiss()
                    case .failure(let error):
                        hasHandledResult = true
                        onFail(error.localizedDescription)
                        dismiss()
                    }
                }
                .ignoresSafeArea()

                VStack {
                    Spacer()
                    Text("Align the QR code inside the camera frame.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.bottom, 24)
                }
            }
            .navigationTitle("Scan QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
        }
    }
}

private struct QRCodeCameraView: UIViewControllerRepresentable {
    let onResult: (Result<String, Error>) -> Void

    func makeUIViewController(context: Context) -> QRCodeScannerViewController {
        let controller = QRCodeScannerViewController()
        controller.onResult = onResult
        return controller
    }

    func updateUIViewController(_ uiViewController: QRCodeScannerViewController, context: Context) {}
}

private final class QRCodeScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onResult: ((Result<String, Error>) -> Void)?

    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasDeliveredResult = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureScanner()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.layer.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        captureSession?.stopRunning()
    }

    deinit {
        captureSession?.stopRunning()
    }

    private func configureScanner() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setupCaptureSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted {
                        self.setupCaptureSession()
                    } else {
                        self.emitError("Camera access denied. Enable camera access in Settings.")
                    }
                }
            }
        case .denied, .restricted:
            emitError("Camera access denied. Enable camera access in Settings.")
        @unknown default:
            emitError("Camera is unavailable on this device.")
        }
    }

    private func setupCaptureSession() {
        guard captureSession == nil else {
            captureSession?.startRunning()
            return
        }

        let session = AVCaptureSession()

        guard let videoDevice = AVCaptureDevice.default(for: .video) else {
            emitError("No camera found on this device.")
            return
        }

        guard let videoInput = try? AVCaptureDeviceInput(device: videoDevice) else {
            emitError("Unable to read camera input.")
            return
        }

        guard session.canAddInput(videoInput) else {
            emitError("Unable to configure camera input.")
            return
        }
        session.addInput(videoInput)

        let metadataOutput = AVCaptureMetadataOutput()
        guard session.canAddOutput(metadataOutput) else {
            emitError("Unable to configure QR scanner output.")
            return
        }

        session.addOutput(metadataOutput)
        metadataOutput.setMetadataObjectsDelegate(self, queue: .main)
        metadataOutput.metadataObjectTypes = [.qr]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.layer.bounds
        view.layer.insertSublayer(preview, at: 0)

        captureSession = session
        previewLayer = preview
        session.startRunning()
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !hasDeliveredResult else { return }
        guard
            let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
            object.type == .qr,
            let value = object.stringValue,
            !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }

        hasDeliveredResult = true
        captureSession?.stopRunning()
        onResult?(.success(value))
    }

    private func emitError(_ message: String) {
        guard !hasDeliveredResult else { return }
        hasDeliveredResult = true
        onResult?(.failure(QRScannerError(message: message)))
    }
}

private struct QRScannerError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

struct AddPatientSheet: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var notes = ""
    @State private var includeBirthdate = false
    @State private var birthdate = Date()
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedPhotoData: Data?

    var body: some View {
        NavigationStack {
            Form {
                Section("Patient Information") {
                    HStack {
                        Spacer()
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            VStack(spacing: 8) {
                                AvatarCircleView(
                                    base64: nil,
                                    imageData: selectedPhotoData,
                                    name: name.isEmpty ? "Patient" : name,
                                    size: 84
                                )
                                Text("Add Patient Photo")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(CVTheme.primaryDeep)
                            }
                        }
                        Spacer()
                    }
                    TextField("Full name", text: $name)
                    TextField("Email (optional)", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                    TextField("Phone", text: $phone)
                    TextField("Notes", text: $notes, axis: .vertical)
                    Toggle("Add birthdate", isOn: $includeBirthdate.animation())
                    if includeBirthdate {
                        DatePicker("Birthdate", selection: $birthdate, displayedComponents: .date)
                    }
                }

                Section {
                    Button("Create Patient") {
                        Task {
                            await clinicVM.addPatient(
                                name: name,
                                email: email,
                                phone: phone,
                                notes: notes,
                                birthdate: includeBirthdate ? birthdate : nil,
                                photoData: selectedPhotoData
                            )
                            dismiss()
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("New Patient")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    selectedPhotoData = data
                }
            }
        }
    }
}
