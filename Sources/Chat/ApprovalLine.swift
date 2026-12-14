import SwiftUI

struct ApprovalLine: View {
    let prefix: String?
    let text: String

    var body: some View {
        Text(attributed)
    }

    private var attributed: AttributedString {
        var value = AttributedString(text)
        guard let prefix else { return value }
        var label = AttributedString(prefix + " ")
        label.foregroundColor = .secondary
        value.insert(label, at: value.startIndex)
        return value
    }
}
