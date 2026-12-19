import SwiftUI

struct RequestDeadlineScope<Content: View>: View {
    let endsAt: Date?
    @ViewBuilder let content: Content

    var body: some View {
        if let endsAt {
            TimelineView(.explicit(RequestDeadline.refreshDates(endsAt: endsAt, from: .now))) { context in
                content.environment(\.requestDeadline, RequestDeadline(endsAt: endsAt, now: context.date))
            }
        } else {
            content
        }
    }
}
