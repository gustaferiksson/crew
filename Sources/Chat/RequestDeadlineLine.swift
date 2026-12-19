import SwiftUI

struct RequestDeadlineLine: View {
    @Environment(\.requestDeadline) private var deadline

    var body: some View {
        if let deadline {
            Group {
                if deadline.isExpired {
                    Text("Expired")
                } else {
                    Text("Expires \(Text(.currentDate, format: .reference(to: deadline.endsAt, allowedFields: [.minute])))")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .onChange(of: deadline.isExpired) { _, isExpired in
                guard isExpired else { return }
                AccessibilityNotification.Announcement(String(localized: "Expired")).post()
            }
        }
    }
}
