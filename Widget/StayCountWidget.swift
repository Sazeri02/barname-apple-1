import StayCore
import SwiftUI
import WidgetKit

struct StayEntry: TimelineEntry {
    let date: Date
    let isPro: Bool
    let rule: StayRule?
    let status: RuleStatus?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> StayEntry {
        let rule = StayRule.schengen()
        let today = Day.today()
        let trips = [Trip(country: "FR", entry: today.advanced(by: -31))]
        return StayEntry(date: .now, isPro: true, rule: rule, status: StayEngine(trips: trips, today: today).status(rule))
    }

    func getSnapshot(in context: Context, completion: @escaping (StayEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StayEntry>) -> Void) {
        // Counts change at midnight; the app also reloads the widget whenever data changes.
        let midnight = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400))
        completion(Timeline(entries: [entry()], policy: .after(midnight)))
    }

    private func entry() -> StayEntry {
        let data = AppData.load()
        let engine = StayEngine(trips: data.trips)
        let rule = data.rules.first
        return StayEntry(date: .now, isPro: Shared.isPro, rule: rule, status: rule.map(engine.status))
    }
}

struct StayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StayEntry

    var body: some View {
        if !entry.isPro {
            VStack(spacing: 6) {
                Image(systemName: "lock.fill")
                Text("Widgets are part of StayCount Pro").font(.caption).multilineTextAlignment(.center)
            }
        } else if let rule = entry.rule, let status = entry.status {
            let h = status.headline(rule.kind)
            switch family {
            case .accessoryCircular:
                Gauge(value: status.fraction) {
                    Text("days")
                } currentValueLabel: {
                    Text(h.value)
                }
                .gaugeStyle(.accessoryCircular)
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Text(rule.name).font(.caption.bold())
                    Text("\(h.value) \(h.caption)")
                    if let last = status.mustLeaveBy { Text("Leave by \(last.formatted)").font(.caption) }
                }
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Text(rule.name).font(.caption.bold()).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(h.value)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(status.isWarning ? .orange : .primary)
                        .minimumScaleFactor(0.5)
                    Text(h.caption).font(.caption).foregroundStyle(.secondary)
                    ProgressView(value: status.fraction).tint(status.isWarning ? .orange : .indigo)
                    if let last = status.mustLeaveBy {
                        Text("Leave by \(last.formatted)").font(.caption2.bold())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            Text("Add a rule in StayCount").font(.caption)
        }
    }
}

@main
struct StayCountWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StayCountWidget", provider: Provider()) { entry in
            StayWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Days Left")
        .description("Days left under your first rule.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}
