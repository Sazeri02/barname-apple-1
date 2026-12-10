import StayCore
import UserNotifications

/// Local reminders before a limit is reached. Pro feature.
enum Alerts {
    static let enabledKey = "alerts"

    static var isEnabled: Bool {
        get { Shared.defaults.bool(forKey: enabledKey) }
        set { Shared.defaults.set(newValue, forKey: enabledKey) }
    }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(engine: StayEngine, rules: [StayRule]) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard isEnabled, Shared.isPro else { return }

        for rule in rules {
            let status = engine.status(rule)
            if let last = status.mustLeaveBy {
                for before in [14, 7, 1] {
                    let left = before + 1
                    schedule(center, id: "\(rule.id)-\(before)", on: last.advanced(by: -before),
                             title: "\(rule.name): \(left) days left",
                             body: "Your last allowed day is \(last.formatted). Plan your exit.")
                }
                schedule(center, id: "\(rule.id)-last", on: last,
                         title: "\(rule.name): last day today",
                         body: "Today is your last allowed day. Staying longer breaks the rule.")
            }
            if let v = status.firstViolation, v > engine.today {
                schedule(center, id: "\(rule.id)-plan", on: v.advanced(by: -7),
                         title: "Upcoming trip breaks \(rule.name)",
                         body: "Your planned travel goes over the limit on \(v.formatted). Adjust it in StayCount.")
            }
        }
    }

    private static func schedule(_ center: UNUserNotificationCenter, id: String, on day: Day, title: String, body: String) {
        guard day >= .today() else { return }
        let c = day.civil
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(year: c.year, month: c.month, day: c.day, hour: 9), repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
