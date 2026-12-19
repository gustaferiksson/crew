import SwiftUI

nonisolated struct RequestDeadline: Equatable, Sendable {
    let endsAt: Date
    let isExpired: Bool
}

extension EnvironmentValues {
    @Entry var requestDeadline: RequestDeadline?
}
