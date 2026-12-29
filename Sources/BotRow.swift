import SwiftUI

#if os(macOS)
let rowAvatarSize: CGFloat = 40
let rowPadding: CGFloat = 14
let dotGutter: CGFloat = 10
private let badgeSize: CGFloat = 13
#else
let rowAvatarSize: CGFloat = 52
let rowPadding: CGFloat = 8
let dotGutter: CGFloat = 12
private let badgeSize: CGFloat = 14
#endif
nonisolated let stripWidth: CGFloat = 98
nonisolated let stripThreshold: CGFloat = 240
nonisolated let stripTileSize = CGSize(width: 78, height: 86)

struct BotNameLabel: View {
    let title: String
    let serverName: String?
    let role: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if let serverName {
                Text(title)
                Text(verbatim: " · \(serverName)")
                    .font(.subheadline)
                    .fontWeight(.regular)
                    .foregroundStyle(.secondary)
                    .layoutPriority(1)
            } else if let role {
                Text("\(title)\(Text(verbatim: " · \(role)").font(.subheadline).fontWeight(.regular).foregroundStyle(.secondary))")
            } else {
                Text(title)
            }
        }
        .font(.headline)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [title, serverName ?? role].compactMap { $0 }.joined(separator: ", ")))
    }
}

struct RowTime: View {
    let date: Date?
    let unreachableServer: String?

    var body: some View {
        HStack(spacing: 4) {
            if let unreachableServer {
                Image(systemName: "wifi.exclamationmark")
                    .accessibilityLabel(Text("Can't reach \(unreachableServer)"))
            }
            if let date { Text(date.rowLabel) }
        }
        .foregroundStyle(.secondary)
    }
}

struct BotRow: View {
    let bot: Bot
    let photo: Image?
    let isOpen: Bool
    let serverName: String?
    let unreachableServer: String?
    @Environment(\.displayScale) private var displayScale
    @Environment(BotStore.self) private var store
    @Environment(ChatSessions.self) private var chats
    @Environment(ChatDrafts.self) private var drafts

    var body: some View {
        let summary = chats.summary(of: bot, in: store)
        let status = unreachableServer == nil || summary.status == .unread ? summary.status : .idle
        HStack(spacing: 0) {
            Circle()
                .fill(.tint)
                .frame(width: 8, height: 8)
                .opacity(status == .unread ? 1 : 0)
                .frame(width: dotGutter)
                .accessibilityHidden(true)
            BotAvatar(bot: bot, status: status, photo: photo, size: rowAvatarSize)
                .environment(\.avatarsFollowPointer, true)
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    BotNameLabel(title: bot.title, serverName: serverName, role: bot.role)
                    Spacer(minLength: 4)
                    trailingLabel(summary)
                        .font(.subheadline)
                        .lineLimit(1)
                        .fixedSize()
                }
                Group {
                    if !isOpen, let draft = drafts.preview(for: bot.id) {
                        Text("\(Text("Draft:").foregroundStyle(.red)) \(draft)")
                    } else {
                        Text(summary.preview.isEmpty ? bot.description ?? "" : summary.preview)
                    }
                }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            #if os(macOS)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(.separator)
                    .frame(height: 1 / displayScale)
                    .padding(.trailing, -12)
                    .offset(y: rowPadding)
            }
            #endif
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(status == .unread ? Text("Unread") : Text(verbatim: ""))
    }

    @ViewBuilder
    private func trailingLabel(_ summary: BotSummary) -> some View {
        if unreachableServer != nil {
            RowTime(date: summary.time, unreachableServer: unreachableServer)
        } else if case .waiting(let kind) = summary.status {
            Text(verbatim: BotStatus.waiting(kind).label ?? "")
                .foregroundStyle(.orange)
        } else if summary.status == .working {
            Label("Working", systemImage: "ellipsis")
                .symbolEffect(.variableColor.iterative)
                .foregroundStyle(.green)
        } else if summary.status == .failed {
            Text("Failed")
                .foregroundStyle(.red)
        } else {
            RowTime(date: summary.time, unreachableServer: nil)
        }
    }
}

extension BotStatus {
    var label: String? {
        if case .waiting(let kind) = self {
            return kind == .payment ? String(localized: "Wants to pay") : kind == .approval ? String(localized: "Needs approval") : String(localized: "Waiting for you")
        }
        if self == .working { return String(localized: "Working") }
        if self == .failed { return String(localized: "Failed") }
        if self == .unread { return String(localized: "Unread") }
        return nil
    }
}

struct StripTile<Avatar: View>: View {
    let name: String
    @ViewBuilder let avatar: Avatar

    var body: some View {
        VStack(spacing: 6) {
            avatar
            Text(name)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.top, 15)
        .padding(.horizontal, 4)
        .frame(width: stripTileSize.width, height: stripTileSize.height, alignment: .top)
        .frame(minWidth: 0, maxWidth: .infinity)
    }
}

struct BotStripTile: View {
    let bot: Bot
    let photo: Image?
    let isOpen: Bool
    var serverName: String?
    var unreachableServer: String?
    @Environment(BotStore.self) private var store
    @Environment(ChatSessions.self) private var chats
    @Environment(ChatDrafts.self) private var drafts

    var body: some View {
        let current = chats.status(of: bot.id, in: store)
        let status = unreachableServer == nil || current == .unread ? current : .idle
        let badge: (symbol: String, color: Color)? = if unreachableServer != nil {
            ("wifi.exclamationmark", .orange)
        } else if case .waiting = status {
            ("exclamationmark", .orange)
        } else if status == .working {
            ("ellipsis", .green)
        } else if status == .failed {
            ("xmark", .red)
        } else {
            nil
        }
        StripTile(name: serverName ?? bot.title) {
            BotAvatar(bot: bot, status: status, photo: photo, size: rowAvatarSize)
                .environment(\.avatarsFollowPointer, true)
                .mask {
                    ZStack(alignment: .bottomTrailing) {
                        Rectangle()
                            .padding(-rowAvatarSize / 4)
                        if badge != nil {
                            Circle()
                                .frame(width: badgeSize + 4, height: badgeSize + 4)
                                .offset(x: 2, y: 2)
                                .blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
                }
                .overlay(alignment: .bottomTrailing) {
                    if let badge {
                        Image(systemName: badge.symbol)
                            .font(.system(size: badgeSize * 0.6, weight: .heavy))
                            .symbolEffect(.variableColor.iterative, isActive: status == .working)
                            .foregroundStyle(.white)
                            .frame(width: badgeSize, height: badgeSize)
                            .background(badge.color, in: .circle)
                    }
                }
                .overlay(alignment: .leading) {
                    Circle()
                        .fill(.tint)
                        .frame(width: 8, height: 8)
                        .opacity(status == .unread ? 1 : 0)
                        .offset(x: -dotGutter / 2 - 4)
                }
        }
        .help([bot.title, serverName ?? bot.role].compactMap { $0 }.joined(separator: " · "))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [bot.title, serverName ?? bot.role].compactMap { $0 }.joined(separator: ", ")))
        .accessibilityValue(Text(verbatim: [status.label, unreachableServer.map { String(localized: "Can't reach \($0)") }, isOpen ? nil : drafts.preview(for: bot.id).map { _ in String(localized: "Draft") }].compactMap { $0 }.joined(separator: ", ")))
    }
}

extension Date {
    var rowLabel: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) { return formatted(date: .omitted, time: .shortened) }
        if calendar.isDateInYesterday(self) { return String(localized: "Yesterday") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: self), to: calendar.startOfDay(for: .now)).day ?? .max
        if days < 7 { return formatted(.dateTime.weekday(.wide)) }
        if calendar.isDate(self, equalTo: .now, toGranularity: .year) { return formatted(.dateTime.day().month(.abbreviated)) }
        return formatted(.dateTime.day().month(.abbreviated).year())
    }
}
