import SwiftUI
import PhotosUI

struct MessagingCenterView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    @State private var showOnlyActive = true
    @State private var searchText = ""

    private var filteredGrants: [PatientAccessGrant] {
        let grants = clinicVM.accessGrants.sorted { $0.createdAt > $1.createdAt }
        let scoped = showOnlyActive ? grants.filter(\.isCurrentlyActive) : grants
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return scoped
        }
        return scoped.filter {
            $0.patientName.localizedCaseInsensitiveContains(searchText)
            || $0.accessCode.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func patientPhotoBase64(for grant: PatientAccessGrant) -> String? {
        clinicVM.patients.first(where: { $0.id == grant.patientId })?.photoBase64
    }

    private func lastMessagePreview(for grant: PatientAccessGrant) -> String {
        guard let latest = clinicVM.messagesForGrant(grant.id).last else {
            return "No messages yet."
        }

        if latest.imageBase64 != nil && latest.text.isEmpty {
            return "\(latest.senderLabel): shared an image"
        }
        return "\(latest.senderLabel): \(latest.text)"
    }

    private func lastMessageTime(for grant: PatientAccessGrant) -> String {
        guard let latest = clinicVM.messagesForGrant(grant.id).last else { return "" }
        return latest.createdAt.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        ZStack {
            CVTheme.pageGradient.ignoresSafeArea()

            ScrollView {
                channelsContent
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await clinicVM.refreshDashboard()
        }
    }

    private var channelsContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            channelsTitleSection
            channelsSearchSection
            channelsFilterSection
            emptyChannelsSection
            channelsListSection
        }
    }

    private var channelsTitleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Patient Channels")
                .font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Private, timed conversations controlled by your clinic.")
                .font(.subheadline)
                .foregroundStyle(CVTheme.secondaryText)
        }
    }

    private var channelsSearchSection: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(CVTheme.secondaryText)
                TextField("Search patient or code", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
            )

            Button {
                showOnlyActive.toggle()
            } label: {
                Image(systemName: showOnlyActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    .font(.system(size: 24))
                    .foregroundStyle(CVTheme.primaryDeep)
                    .frame(width: 42, height: 42)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
                    )
            }
        }
    }

    private var channelsFilterSection: some View {
        HStack(spacing: 8) {
            Button {
                showOnlyActive = true
            } label: {
                ChannelHeaderPill(title: "Active", selected: showOnlyActive)
            }

            Button {
                showOnlyActive = false
            } label: {
                ChannelHeaderPill(title: "All", selected: !showOnlyActive)
            }
        }
    }

    @ViewBuilder
    private var emptyChannelsSection: some View {
        if filteredGrants.isEmpty {
            CVCard {
                VStack(alignment: .leading, spacing: 7) {
                    Text("No channels found")
                        .font(.headline)
                    Text("Create one from a patient profile to start secure messaging.")
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                }
            }
        }
    }

    private var channelsListSection: some View {
        VStack(spacing: 10) {
            ForEach(filteredGrants) { grant in
                channelRow(grant)
            }
        }
    }

    private func channelRow(_ grant: PatientAccessGrant) -> some View {
        NavigationLink(destination: ConversationView(grantId: grant.id)) {
            ChannelRowCard(
                patientName: grant.patientName,
                accessCode: grant.accessCode,
                previewText: lastMessagePreview(for: grant),
                timeText: lastMessageTime(for: grant),
                statusTitle: grant.status.title,
                statusStyle: grant.isCurrentlyActive ? .success : .warning,
                avatarBase64: patientPhotoBase64(for: grant)
            )
        }
        .buttonStyle(.plain)
    }
}

struct ConversationView: View {
    @EnvironmentObject private var clinicVM: ClinicViewModel
    let grantId: String

    @State private var draftMessage = ""
    @State private var selectedMessagePhotoItem: PhotosPickerItem?
    @State private var selectedMessagePhotoData: Data?

    private var grant: PatientAccessGrant? {
        clinicVM.accessGrants.first(where: { $0.id == grantId })
    }

    private var conversationMessages: [ClinicMessage] {
        clinicVM.messagesForGrant(grantId)
    }

    private var canSendMessage: Bool {
        !draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedMessagePhotoData != nil
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [CVTheme.primary.opacity(0.16), CVTheme.background, CVTheme.backgroundAlt.opacity(0.6)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            conversationLayout
        }
        .navigationTitle("Chat")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedMessagePhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    selectedMessagePhotoData = data
                }
            }
        }
    }

    @ViewBuilder
    private var conversationLayout: some View {
        if let grant {
            VStack(spacing: 0) {
                conversationHeader(grant)
                conversationMessagesSection
                conversationComposer(grant)
            }
        } else {
            VStack {
                Spacer()
                Text("Channel not found.")
                    .foregroundStyle(CVTheme.secondaryText)
                Spacer()
            }
        }
    }

    private func conversationHeader(_ grant: PatientAccessGrant) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                AvatarCircleView(
                    base64: clinicVM.patients.first(where: { $0.id == grant.patientId })?.photoBase64,
                    imageData: nil,
                    name: grant.patientName,
                    size: 46
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(grant.patientName)
                        .font(.headline)
                    Text("Access code \(grant.accessCode)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CVTheme.primaryDark)
                }
                Spacer()
                StatusChip(text: grant.status.title, style: grant.isCurrentlyActive ? .success : .warning)
            }

            Text("Expires \(grant.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CVTheme.border.opacity(0.85), lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private var conversationMessagesSection: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(conversationMessages) { message in
                    MessageBubble(message: message)
                        .padding(.horizontal, 14)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
    }

    private func conversationComposer(_ grant: PatientAccessGrant) -> some View {
        VStack(spacing: 9) {
            if grant.isCurrentlyActive {
                attachmentPreview
                composerRow
            }

            HStack {
                Button("Simulate Patient Reply") {
                    Task { await clinicVM.simulatePatientReply(grantId: grantId) }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(CVTheme.primaryDeep)

                Spacer()

                Text("Secure channel")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(CVTheme.secondaryText)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.9))
        .overlay(
            Rectangle()
                .frame(height: 0.5)
                .foregroundStyle(CVTheme.border.opacity(0.7)),
            alignment: .top
        )
    }

    @ViewBuilder
    private var attachmentPreview: some View {
        if let imageData = selectedMessagePhotoData, let selectedImage = UIImage(data: imageData) {
            HStack {
                Image(uiImage: selectedImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ready to send")
                        .font(.caption.weight(.semibold))
                    Text("Photo attachment")
                        .font(.caption2)
                        .foregroundStyle(CVTheme.secondaryText)
                }
                Spacer()
                Button {
                    selectedMessagePhotoData = nil
                    selectedMessagePhotoItem = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(CVTheme.secondaryText)
                }
            }
            .padding(10)
            .background(CVTheme.cardBlue)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var composerRow: some View {
        HStack(spacing: 9) {
            PhotosPicker(selection: $selectedMessagePhotoItem, matching: .images) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(CVTheme.primaryDeep)
            }

            TextField("Type message...", text: $draftMessage, axis: .vertical)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.85), lineWidth: 1)
                )

            ChatComposerButton(icon: "paperplane.fill") {
                let text = draftMessage
                let imageData = selectedMessagePhotoData
                draftMessage = ""
                selectedMessagePhotoData = nil
                selectedMessagePhotoItem = nil
                Task {
                    await clinicVM.sendClinicMessage(text: text, grantId: grantId, imageData: imageData)
                }
            }
            .disabled(!canSendMessage)
        }
    }
}

