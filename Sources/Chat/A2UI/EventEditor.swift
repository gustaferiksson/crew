#if os(iOS)
import EventKit
import EventKitUI

private final class EventEditorDelegate: NSObject, EKEventEditViewDelegate {
    static let shared = EventEditorDelegate()

    func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
        controller.dismiss(animated: true)
    }
}

func presentEventEditor(for details: CalendarEvent) {
    guard let top = topPresentedController() else { return }
    let store = EKEventStore()
    let event = EKEvent(eventStore: store)
    event.title = details.title
    event.startDate = details.start
    event.endDate = details.end
    event.isAllDay = details.isAllDay
    event.location = details.location
    event.notes = details.notes
    event.calendar = store.defaultCalendarForNewEvents
    let editor = EKEventEditViewController()
    editor.eventStore = store
    editor.event = event
    editor.editViewDelegate = EventEditorDelegate.shared
    top.present(editor, animated: true)
}
#endif
