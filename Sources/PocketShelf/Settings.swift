import Foundation

final class Settings {
    static let shared = Settings()

    enum Sensitivity: Int, CaseIterable {
        case low = 0, medium, high

        var title: String {
            switch self {
            case .low: return "Low"
            case .medium: return "Medium"
            case .high: return "High"
            }
        }

        /// How many left/right direction changes within the time window count as a "shake".
        var requiredReversals: Int {
            switch self {
            case .low: return 4
            case .medium: return 3
            case .high: return 2
            }
        }
    }

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            "shakeEnabled": true,
            "shiftToOpen": false,
            "removeAfterDragOut": true,
            "sensitivity": Sensitivity.medium.rawValue,
        ])
    }

    var shakeEnabled: Bool {
        get { defaults.bool(forKey: "shakeEnabled") }
        set { defaults.set(newValue, forKey: "shakeEnabled") }
    }

    var shiftToOpen: Bool {
        get { defaults.bool(forKey: "shiftToOpen") }
        set { defaults.set(newValue, forKey: "shiftToOpen") }
    }

    var removeAfterDragOut: Bool {
        get { defaults.bool(forKey: "removeAfterDragOut") }
        set { defaults.set(newValue, forKey: "removeAfterDragOut") }
    }

    var sensitivity: Sensitivity {
        get { Sensitivity(rawValue: defaults.integer(forKey: "sensitivity")) ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "sensitivity") }
    }
}
