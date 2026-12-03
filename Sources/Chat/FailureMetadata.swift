import Foundation

nonisolated struct FailureMetadata: Decodable, Sendable {
    let error: String?
    let errorSurface: LimitFailure.Surface?
    let reactions: [Reaction]?

    private enum CodingKeys: CodingKey {
        case error, errorSurface, reactions
    }

    init(from decoder: any Decoder) throws {
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        error = try? container?.decodeIfPresent(String.self, forKey: .error)
        errorSurface = try? container?.decodeIfPresent(LimitFailure.Surface.self, forKey: .errorSurface)
        reactions = try? container?.decodeIfPresent([Reaction].self, forKey: .reactions)
    }
}
