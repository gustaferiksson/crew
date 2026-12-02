import A2UICore
import A2UIJSON
import A2UISwiftUI
import BasicCatalog
import BasicCatalogSwiftUI
import JSONSchema
import SwiftUI

let crewCatalogID = "https://crew.gustaf.dev/catalogs/crew/v1.json"

let crewCatalogs: [Catalog<ComponentImplementation>] = {
    let crewComponents = [
        ComponentImplementation(api: BasicCatalogComponents.text) { CrewText(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.image) { CrewImage(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.column) { CrewColumn(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.card) { CrewCard(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.button) { CrewButton(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.checkBox) { CrewCheckBox(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.choicePicker) { CrewChoicePicker(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.textField) { CrewTextField(node: $0) },
        ComponentImplementation(api: BasicCatalogComponents.dateTimeInput) { CrewDateTimeInput(node: $0) },
        ComponentImplementation(name: "Header", schema: crewSchema("Header", required: ["title"], properties: """
            "title": {"type": "string"}, "subtitle": {"type": "string"}, "symbol": {"type": "string"},
            "image": {"type": "string"}, "tone": \(toneSchema)
            """)) { CrewHeader(node: $0) },
        ComponentImplementation(name: "Steps", schema: crewSchema("Steps", required: ["items"], properties: """
            "items": {"type": "array", "items": {"anyOf": [{"type": "string"}, {"type": "object", "required": ["text"], "properties": {
              "text": {"type": "string"}, "seconds": {"type": "number"}}}]}}
            """)) { CrewSteps(node: $0) },
        ComponentImplementation(name: "Timer", schema: crewSchema("Timer", required: ["seconds"], properties: """
            "label": {"type": "string"}, "seconds": {"type": "number"}
            """)) { CrewTimer(node: $0) },
        ComponentImplementation(name: "Badge", schema: crewSchema("Badge", required: ["text"], properties: """
            "text": {"type": "string"}, "symbol": {"type": "string"}, "tone": \(toneSchema)
            """)) { CrewBadge(node: $0) },
        ComponentImplementation(name: "Table", schema: crewSchema("Table", required: ["columns", "rows"], properties: """
            "columns": {"type": "array", "items": {"type": "string"}},
            "rows": {"type": "array", "items": {"type": "array", "items": {"type": "string"}}}
            """)) { CrewTable(node: $0) },
        ComponentImplementation(name: "KeyValue", schema: crewSchema("KeyValue", required: ["items"], properties: """
            "items": {"type": "array", "items": {"type": "object", "required": ["key", "value"], "properties": {
              "key": {"type": "string"}, "value": {"type": "string"}, "symbol": {"type": "string"}}}}
            """)) { CrewKeyValue(node: $0) },
        ComponentImplementation(name: "Chart", schema: crewSchema("Chart", required: ["labels"], properties: """
            "kind": {"enum": ["bar", "line", "area"]}, "unit": {"type": "string"},
            "labels": {"type": "array", "items": {"type": "string"}},
            "values": {"type": "array", "items": {"type": "number"}},
            "series": {"type": "array", "items": {"type": "object", "required": ["name", "values"], "properties": {
              "name": {"type": "string"}, "values": {"type": "array", "items": {"type": "number"}}}}}
            """)) { CrewChart(node: $0) },
        ComponentImplementation(name: "Map", schema: crewSchema("Map", required: ["markers"], properties: """
            "markers": {"type": "array", "items": {"type": "object", "required": ["title", "latitude", "longitude"], "properties": {
              "title": {"type": "string"}, "latitude": {"type": "number"}, "longitude": {"type": "number"}}}},
            "region": {"type": "object", "required": ["latitude", "longitude"], "properties": {
              "latitude": {"type": "number"}, "longitude": {"type": "number"}, "span": {"type": "number"}}}
            """)) { CrewMap(node: $0) },
        ComponentImplementation(name: "Stat", schema: crewSchema("Stat", required: ["items"], properties: """
            "items": {"type": "array", "items": {"type": "object", "required": ["label", "value"], "properties": {
              "label": {"type": "string"}, "value": {"type": "string"}, "delta": {"type": "string"},
              "symbol": {"type": "string"}, "tone": \(toneSchema)}}}
            """)) { CrewStat(node: $0) },
        ComponentImplementation(name: "Gallery", schema: crewSchema("Gallery", required: ["items"], properties: """
            "style": {"enum": ["grid", "strip"]},
            "items": {"type": "array", "items": {"type": "object", "required": ["url"], "properties": {
              "url": {"type": "string"}, "caption": {"type": "string"}, "link": {"type": "string"}}}}
            """)) { CrewGallery(node: $0) },
        ComponentImplementation(name: "Timeline", schema: crewSchema("Timeline", required: ["items"], properties: """
            "items": {"type": "array", "items": {"type": "object", "required": ["time", "title"], "properties": {
              "time": {"type": "string"}, "title": {"type": "string"}, "detail": {"type": "string"},
              "symbol": {"type": "string"}, "tone": \(toneSchema), "done": {"type": "boolean"}}}}
            """)) { CrewTimeline(node: $0) },
        ComponentImplementation(name: "AddToCalendar", schema: crewSchema("AddToCalendar", required: ["title", "start"], properties: """
            "title": {"type": "string"}, "start": {"type": "string"}, "end": {"type": "string"},
            "allDay": {"type": "boolean"}, "location": {"type": "string"}, "notes": {"type": "string"}
            """)) { CrewAddToCalendar(node: $0) },
        ComponentImplementation(name: "Directions", schema: crewSchema("Directions", required: ["name", "latitude", "longitude"], properties: """
            "name": {"type": "string"}, "latitude": {"type": "number"}, "longitude": {"type": "number"},
            "mode": {"enum": ["driving", "walking", "transit"]}
            """)) { CrewDirections(node: $0) },
        ComponentImplementation(name: "Stepper", schema: crewSchema("Stepper", required: ["value"], properties: """
            "label": {"type": "string"}, "min": {"type": "number"}, "max": {"type": "number"},
            "value": {"$ref": "https://a2ui.org/schemas/v0_9_1/common.json#/$defs/DynamicNumber"}
            """)) { CrewStepper(node: $0) },
        ComponentImplementation(name: "Carousel", schema: crewSchema("Carousel", required: ["items"], properties: """
            "items": {"type": "array", "items": {"type": "object", "required": ["title"], "properties": {
              "title": {"type": "string"}, "subtitle": {"type": "string"}, "price": {"type": "string"}, "badge": {"type": "string"},
              "tone": \(toneSchema), "image": {"type": "string"}, "url": {"type": "string"}, "text": {"type": "string"}}}}
            """)) { CrewCarousel(node: $0) },
    ]
    let components = BasicCatalogImplementation.allComponents + crewComponents
    return [(crewCatalogID, A2UIProtocolVersion.v09), (V09BasicCatalog.catalogURI, .v09), (V09BasicCatalog.v091CatalogURI, .v091)].map { id, version in
        Catalog(id: id, protocolVersion: version, components: components, functions: V09BasicCatalog.functions + [ScaleFunction()], themeSchema: V09BasicCatalog.themeSchema)
    }
}()

private let toneSchema = #"{"enum": ["neutral", "info", "success", "warning", "critical", "accent"]}"#

private func crewSchema(_ name: String, required: [String], properties: String) -> Schema {
    try! Schema(instance: """
        {"type": "object", "required": ["component", \(required.map { "\"\($0)\"" }.joined(separator: ", "))], "properties": {
          "component": {"const": "\(name)"}, \(properties)}}
        """, remoteSchemas: A2UICommonSchema.allSchemas)
}
