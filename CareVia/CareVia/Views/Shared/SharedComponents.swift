import SwiftUI
import UIKit

struct DashboardStatCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(CVTheme.primaryDeep)
                    .padding(9)
                    .background(CVTheme.primary.opacity(0.18))
                    .clipShape(Circle())
                Spacer()
            }
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
            Text(title)
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color.white, CVTheme.cardBlue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: CVTheme.primary.opacity(0.08), radius: 8, x: 0, y: 4)
    }
}

struct DashboardTagChip: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.2))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
            )
    }
}

struct ChannelHeaderPill: View {
    let title: String
    let selected: Bool

    var body: some View {
        Text(title)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(selected ? CVTheme.primaryDeep : CVTheme.cardBlue)
            .foregroundStyle(selected ? .white : CVTheme.primaryDeep)
            .clipShape(Capsule())
    }
}

struct ChatComposerButton: View {
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(CVTheme.primaryDeep)
                .clipShape(Circle())
        }
    }
}

struct ChannelRowCard: View {
    let patientName: String
    let accessCode: String
    let previewText: String
    let timeText: String
    let statusTitle: String
    let statusStyle: StatusChipStyle
    let avatarBase64: String?

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            AvatarCircleView(
                base64: avatarBase64,
                imageData: nil,
                name: patientName,
                size: 52
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(patientName).font(.headline)
                    Spacer()
                    Text(timeText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(CVTheme.secondaryText)
                }
                Text("Code: \(accessCode)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CVTheme.primaryDark)
                Text(previewText)
                    .font(.subheadline)
                    .lineLimit(1)
                    .foregroundStyle(CVTheme.secondaryText)
            }

            Spacer()

            StatusChip(text: statusTitle, style: statusStyle)
        }
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: CVTheme.primary.opacity(0.09), radius: 8, x: 0, y: 4)
    }
}

struct AppointmentCardView: View {
    let appointment: AppointmentRecord
    let onMessageTap: () -> Void
    let onCallTap: () -> Void
    let onRescheduleTap: () -> Void

    private var statusStyle: StatusChipStyle {
        switch appointment.status {
        case .completed:
            return .success
        case .cancelled:
            return .warning
        case .scheduled, .confirmed:
            return .info
        }
    }

    private var visitTypeText: String {
        appointment.reason.lowercased().contains("video") ? "Video visit" : "In-person"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    StatusChip(text: appointment.status.title, style: statusStyle)
                    Text(appointment.patientName)
                        .font(.headline)
                    Text(appointment.reason)
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.caption)
                        Text(appointment.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                    }
                    .foregroundStyle(CVTheme.secondaryText)

                    Text(visitTypeText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CVTheme.primaryDeep)
                }

                Spacer(minLength: 10)

                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [CVTheme.cardBlue, Color.white],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "stethoscope.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 68, height: 68)
                        .foregroundStyle(CVTheme.primary.opacity(0.7))
                }
                .frame(width: 112, height: 104)
            }

            HStack(spacing: 10) {
                actionPill("Message", systemImage: "message", action: onMessageTap)
                actionPill("Call doctor", systemImage: "phone", action: onCallTap)
                actionPill("Reschedule", systemImage: "calendar.badge.clock", action: onRescheduleTap)
            }
        }
        .padding(13)
        .background(
            LinearGradient(
                colors: [Color.white, CVTheme.cardBlue.opacity(0.82)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CVTheme.border.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: CVTheme.primary.opacity(0.14), radius: 10, x: 0, y: 5)
    }

    private func actionPill(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(CVTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.92))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CVTheme.border.opacity(0.75), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct RescheduleAppointmentSheet: View {
    let appointment: AppointmentRecord
    let onSave: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var newDate: Date

    init(appointment: AppointmentRecord, onSave: @escaping (Date) -> Void) {
        self.appointment = appointment
        self.onSave = onSave
        _newDate = State(initialValue: appointment.date)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Appointment") {
                    Text(appointment.patientName)
                        .font(.headline)
                    Text(appointment.reason)
                        .font(.subheadline)
                        .foregroundStyle(CVTheme.secondaryText)
                }

                Section("New Date & Time") {
                    DatePicker("Reschedule to", selection: $newDate)
                }

                Section {
                    Button("Save new time") {
                        onSave(newDate)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .navigationTitle("Reschedule")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct MessageBubble: View {
    let message: ClinicMessage

    var body: some View {
        HStack {
            if message.senderRole == .patient {
                bubble
                Spacer(minLength: 30)
            } else {
                Spacer(minLength: 30)
                bubble
            }
        }
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message.senderLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(message.senderRole == .clinic ? Color.white.opacity(0.85) : CVTheme.secondaryText)

            if let attachedImage {
                Image(uiImage: attachedImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: 220, maxHeight: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if !message.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(message.text)
                    .font(.body)
                    .foregroundStyle(message.senderRole == .clinic ? .white : CVTheme.text)
            }

            Text(message.createdAt.formatted(date: .omitted, time: .shortened))
                .font(.caption2)
                .foregroundStyle(message.senderRole == .clinic ? Color.white.opacity(0.75) : CVTheme.secondaryText)
        }
        .padding(11)
        .background(
            message.senderRole == .clinic
            ? LinearGradient(
                colors: [CVTheme.primaryDeep, CVTheme.primaryDark],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            : LinearGradient(
                colors: [Color.white, CVTheme.cardBlue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(message.senderRole == .clinic ? Color.clear : CVTheme.border.opacity(0.75), lineWidth: 1)
        )
        .shadow(color: message.senderRole == .clinic ? CVTheme.primaryDeep.opacity(0.2) : CVTheme.primary.opacity(0.07), radius: 6, x: 0, y: 3)
    }

    private var attachedImage: UIImage? {
        guard
            let base64 = message.imageBase64,
            let data = Data(base64Encoded: base64),
            let image = UIImage(data: data)
        else {
            return nil
        }
        return image
    }
}

struct CVLineInputField: View {
    let title: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .keyboardType(keyboardType)
                .autocorrectionDisabled(true)
                .padding(.vertical, 6)
            Rectangle()
                .fill(CVTheme.border)
                .frame(height: 1)
        }
    }
}

struct CVLineSecureInputField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(CVTheme.secondaryText)
            SecureField("", text: $text)
                .textFieldStyle(.plain)
                .padding(.vertical, 6)
            Rectangle()
                .fill(CVTheme.border)
                .frame(height: 1)
        }
    }
}

struct CVInputField: View {
    let title: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default

    var body: some View {
        TextField(title, text: $text)
            .textFieldStyle(.plain)
            .keyboardType(keyboardType)
            .autocorrectionDisabled(true)
            .padding(12)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
                    .allowsHitTesting(false)
            )
    }
}

struct CVSecureInputField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        SecureField(title, text: $text)
            .textFieldStyle(.plain)
            .padding(12)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(CVTheme.border.opacity(0.9), lineWidth: 1)
                    .allowsHitTesting(false)
            )
    }
}

enum StatusChipStyle {
    case success
    case warning
    case info
}

struct StatusChip: View {
    let text: String
    let style: StatusChipStyle

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(textColor)
            .background(backgroundColor)
            .clipShape(Capsule())
    }

    private var backgroundColor: Color {
        switch style {
        case .success:
            return CVTheme.success.opacity(0.16)
        case .warning:
            return CVTheme.warning.opacity(0.16)
        case .info:
            return CVTheme.primary.opacity(0.16)
        }
    }

    private var textColor: Color {
        switch style {
        case .success:
            return CVTheme.success
        case .warning:
            return CVTheme.warning
        case .info:
            return CVTheme.primaryDark
        }
    }
}

struct AvatarCircleView: View {
    let base64: String?
    let imageData: Data?
    let name: String
    let size: CGFloat

    var body: some View {
        Group {
            if let image = resolvedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [CVTheme.primary.opacity(0.38), CVTheme.primaryDeep.opacity(0.25)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text(initials(from: name))
                        .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                        .foregroundStyle(CVTheme.primaryDeep)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.9), lineWidth: 2)
        )
        .shadow(color: CVTheme.primary.opacity(0.18), radius: 8, x: 0, y: 4)
    }

    private var resolvedImage: UIImage? {
        if let imageData, let image = UIImage(data: imageData) {
            return image
        }

        guard
            let base64,
            let data = Data(base64Encoded: base64),
            let image = UIImage(data: data)
        else {
            return nil
        }
        return image
    }

    private func initials(from fullName: String) -> String {
        let parts = fullName
            .split(separator: " ")
            .prefix(2)
            .map { String($0.prefix(1)) }
        let initials = parts.joined().uppercased()
        return initials.isEmpty ? "DR" : initials
    }
}

private func nonEmpty(_ value: String) -> String? {
    let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return cleaned.isEmpty ? nil : cleaned
}
