import A2UICore
import MapKit
import SwiftUI

struct CrewDirections: View {
    let node: Node

    var body: some View {
        if let name = node.string(for: "name"), let latitude = node.double(for: "latitude"), let longitude = node.double(for: "longitude") {
            let modes = ["driving": MKLaunchOptionsDirectionsModeDriving, "walking": MKLaunchOptionsDirectionsModeWalking, "transit": MKLaunchOptionsDirectionsModeTransit]
            CrewHandoffRow(symbol: "arrow.triangle.turn.up.right.circle.fill", title: "Directions", subtitle: name) {
                let item = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
                item.name = name
                item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: modes[node.string(for: "mode") ?? ""] ?? MKLaunchOptionsDirectionsModeDriving])
            }
        }
    }
}
