import SwiftUI

struct ApprovalCode: View {
    let text: String
    let font: Font

    var body: some View {
        Text(attributed)
            .font(font.monospaced())
    }

    private var attributed: AttributedString {
        var value = AttributedString(text)
        value.languageIdentifier = "und"
        return value
    }
}
