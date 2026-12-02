import A2UICore

private let talkBackComponents: Set<String> = ["Button", "CheckBox", "TextField", "ChoicePicker", "DateTimeInput", "Slider", "Stepper", "Timer"]

extension SurfaceViewModel {
    var isInline: Bool {
        let components = componentsModel.components.values
        guard components.contains(where: { $0.id == "root" && $0.type != "Card" }) else { return false }

        return !components.contains { component in
            talkBackComponents.contains(component.type)
                || component.type == "Steps" && component.properties["items"]?.arrayValue?.contains { $0["seconds"] != nil } == true
        }
    }
}
