import SwiftUI

enum ApprovalMetrics {
    #if os(iOS)
    static let sourceHeight: CGFloat = 44
    static let moreLabel: CGFloat = 20
    static let corner: CGFloat = 28
    static let bottom: CGFloat = 14
    static let proposalGap: CGFloat = 7
    static let lineGap: CGFloat = 5
    static let actionsGap: CGFloat = 16
    static let buttonGap: CGFloat = 10
    #else
    static let sourceHeight: CGFloat = 34
    static let moreLabel: CGFloat = 18
    static let corner: CGFloat = 22
    static let bottom: CGFloat = 12
    static let proposalGap: CGFloat = 5
    static let lineGap: CGFloat = 4
    static let actionsGap: CGFloat = 12
    static let buttonGap: CGFloat = 8
    #endif
}
