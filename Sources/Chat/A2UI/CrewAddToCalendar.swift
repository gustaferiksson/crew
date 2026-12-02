import A2UICore
import SwiftUI
#if os(macOS)
import AppKit
#endif

struct CrewAddToCalendar: View {
    let node: Node

    var body: some View {
        if let event = CalendarEvent(node: node) {
            let when = event.start.formatted(date: .abbreviated, time: event.isAllDay ? .omitted : .shortened)
            CrewHandoffRow(symbol: "calendar.badge.plus", title: "Add to Calendar", subtitle: "\(event.title) · \(when)") {
                #if os(iOS)
                presentEventEditor(for: event)
                #else
                let file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).ics")
                if (try? event.ics.write(to: file, atomically: true, encoding: .utf8)) != nil {
                    NSWorkspace.shared.open(file)
                }
                #endif
            }
        }
    }
}
