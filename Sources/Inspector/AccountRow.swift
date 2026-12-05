import SwiftUI

struct AccountRow: View {
    let service: AccountService
    let isAdded: Bool

    var body: some View {
        HStack(spacing: 12) {
            ConnectionIcon(name: service.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(service.title)
                    .lineLimit(1)
                Text(service.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if isAdded {
                Text("Added")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
