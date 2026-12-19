import SwiftUI

struct RequestDeadlineScope<Content: View>: View {
    let endsAt: Date?
    @ViewBuilder let content: Content

    var body: some View {
        if let endsAt {
            TimelineView(.explicit([endsAt])) { _ in
                content.environment(\.requestDeadline, RequestDeadline(endsAt: endsAt, isExpired: .now >= endsAt))
            }
        } else {
            content
        }
    }
}
