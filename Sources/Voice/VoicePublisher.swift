#if os(iOS)
import AppIntents
import CoreSpotlight
import WidgetKit

private var siriBots: [BotEntity]?
private var siriUpdate: Task<Void, Never>?

func publish(_ bots: [VoiceBot], of server: String?) {
    guard let url = VoiceBot.cacheURL else { return }
    if VoiceBot.save(bots, of: server, to: url) { WidgetCenter.shared.reloadTimelines(ofKind: PinnedGlance.widgetKind) }

    let entities = VoiceBot.cached().filter { !$0.hidden }.map(BotEntity.init)
    guard entities != siriBots else { return }
    siriBots = entities
    let previous = siriUpdate
    siriUpdate = Task {
        await previous?.value
        try? await CSSearchableIndex.default().deleteAppEntities(ofType: BotEntity.self)
        try? await CSSearchableIndex.default().indexAppEntities(entities)
        CrewShortcuts.updateAppShortcutParameters()
    }
}
#endif
