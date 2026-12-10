import Foundation
import StayCore

/// Data shared between the app and the widget through the App Group container.
enum Shared {
    static let appGroup = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String ?? "group.com.example.staycount"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static var dataURL: URL {
        let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("data.json")
    }

    static var isPro: Bool {
        get { defaults.bool(forKey: "isPro") }
        set { defaults.set(newValue, forKey: "isPro") }
    }
}

struct AppData: Codable {
    var trips: [Trip] = []
    var rules: [StayRule] = [.schengen()]

    static func load() -> AppData {
        guard let data = try? Data(contentsOf: Shared.dataURL),
              let decoded = try? JSONDecoder().decode(AppData.self, from: data) else { return AppData() }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: Shared.dataURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

extension RuleStatus {
    /// Big number + caption for a rule, shared by the app and widget.
    func headline(_ kind: RuleKind) -> (value: String, caption: String) {
        switch kind {
        case .rolling:
            return ("\(Int(max(0, limit - used)))", "days left of \(Int(limit))")
        case .yearly:
            return ("\(Int(used))", "of \(Int(limit)) days")
        case .usSubstantialPresence:
            return (used.formatted(.number.precision(.fractionLength(0...1))), "of 183 weighted days")
        }
    }

    var isWarning: Bool { firstViolation != nil || fraction >= 0.85 }
}

extension Day {
    var formatted: String { date().formatted(date: .abbreviated, time: .omitted) }
}
