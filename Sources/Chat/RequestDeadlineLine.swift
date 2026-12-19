import SwiftUI

struct RequestDeadlineLine: View {
    @Environment(\.requestDeadline) private var deadline

    var body: some View {
        if let deadline {
            Text(deadline.text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .onChange(of: deadline.isExpired) { _, isExpired in
                    guard isExpired else { return }
                    AccessibilityNotification.Announcement(deadline.text).post()
                }
        }
    }
}
