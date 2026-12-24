import ActivityKit
import Foundation

/// The gap after iron, counted down on the Lock Screen and in the Dynamic Island.
struct GapAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var taken: Date
        var until: Date
    }
}
