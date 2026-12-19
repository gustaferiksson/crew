import SwiftUI

nonisolated struct RequestDeadline: Equatable, Sendable {
    let endsAt: Date
    let now: Date

    var isExpired: Bool {
        now >= endsAt
    }

    var text: String {
        let remaining = endsAt.timeIntervalSince(now)
        if remaining <= 0 { return String(localized: "Expired") }
        if remaining <= 60 { return String(localized: "Expires in under a minute") }
        return String(localized: "Expires in \(Int((remaining / 60).rounded(.up))) min")
    }

    static func refreshDates(endsAt: Date, from now: Date) -> [Date] {
        let minutes = max(0, Int(endsAt.timeIntervalSince(now) / 60))
        let boundaries = (0...minutes).reversed().map { endsAt.addingTimeInterval(-Double($0) * 60) }
        return [now] + boundaries.filter { $0 > now }
    }
}

extension EnvironmentValues {
    @Entry var requestDeadline: RequestDeadline?
}
