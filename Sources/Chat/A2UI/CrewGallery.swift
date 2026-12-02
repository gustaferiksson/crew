import A2UICore
import SwiftUI

struct CrewGallery: View {
    let node: Node

    @ScaledMetric private var stripTile: CGFloat = 140

    var body: some View {
        let items = (node.array(for: "items") ?? []).compactMap { $0 as? ResolvedDictionary }.prefix(12)
        if node.string(for: "style") == "strip" {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(items.indices, id: \.self) { index in
                        GalleryTile(item: items[index])
                            .frame(width: stripTile)
                    }
                }
            }
            .scrollIndicators(.hidden)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: min(max(items.count, 1), 3)), spacing: 4) {
                ForEach(items.indices, id: \.self) { index in
                    GalleryTile(item: items[index])
                }
            }
        }
    }
}

private struct GalleryTile: View {
    let item: ResolvedDictionary

    @Environment(\.openURL) private var openURL

    var body: some View {
        let source = item.string(for: "url").flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
        let link = item.string(for: "link").flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil } ?? source
        let caption = item.string(for: "caption")
        Button {
            if let link { openURL(link) }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if let source {
                            CachedImage(url: source) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    Rectangle().fill(.fill.tertiary)
                                }
                            }
                        } else {
                            Rectangle().fill(.fill.tertiary)
                        }
                    }
                    .clipShape(.rect(cornerRadius: 12))
                if let caption {
                    Text(caption)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(caption ?? String(localized: "Image"))
        .accessibilityAddTraits(.isImage)
    }
}
