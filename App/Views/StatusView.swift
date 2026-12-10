import StayCore
import SwiftUI

struct StatusView: View {
    @Environment(TripStore.self) private var store
    @State private var editing: Trip?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let trip = store.currentTrip {
                        HStack {
                            Text(Countries.flag(trip.country)).font(.largeTitle)
                            VStack(alignment: .leading) {
                                Text("You're in \(Countries.name(trip.country))").font(.headline)
                                Text("Day \(trip.length(today: .today())) · since \(trip.entry.formatted)")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding()
                        .background(.background.secondary, in: .rect(cornerRadius: 16))
                    }

                    if store.trips.isEmpty {
                        ContentUnavailableView {
                            Label("No trips yet", systemImage: "airplane.departure")
                        } description: {
                            Text("Add your past and upcoming trips to see how many days you have left.")
                        } actions: {
                            Button("Add a trip") { editing = Trip(country: "FR", entry: .today()) }
                                .buttonStyle(.borderedProminent)
                        }
                    }

                    let engine = store.engine
                    ForEach(store.rules) { rule in
                        RuleCard(rule: rule, status: engine.status(rule))
                    }

                    Text("Informational only, not legal or tax advice.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Status")
            .toolbar {
                Button { editing = Trip(country: store.currentTrip?.country ?? "FR", entry: .today()) } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add trip")
            }
            .sheet(item: $editing) { TripEditor(trip: $0) }
        }
    }
}

struct RuleCard: View {
    @Environment(Purchases.self) private var purchases
    let rule: StayRule
    let status: RuleStatus

    private var locked: Bool { rule.isPremium && !purchases.isPro }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(rule.name).font(.headline)
                Spacer()
                if status.isPresent {
                    Text("Counting today")
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.indigo.opacity(0.15), in: .capsule)
                }
            }

            if locked {
                Button { purchases.showPaywall = true } label: {
                    Label("Unlock with Pro to track this rule", systemImage: "lock.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            } else {
                let h = status.headline(rule.kind)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(h.value)
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                        .foregroundStyle(status.isWarning ? .orange : .primary)
                    Text(h.caption).foregroundStyle(.secondary)
                }
                ProgressView(value: status.fraction)
                    .tint(status.fraction >= 1 ? .red : status.isWarning ? .orange : .indigo)

                VStack(alignment: .leading, spacing: 6) {
                    detail
                }
                .font(.subheadline)
            }
        }
        .padding()
        .background(.background, in: .rect(cornerRadius: 16))
    }

    @ViewBuilder private var detail: some View {
        switch rule.kind {
        case let .rolling(window, _):
            Label("\(Int(status.used)) days used in the last \(window) days", systemImage: "clock.arrow.circlepath")
        case .yearly:
            Label("Since \(status.periodStart.formatted)", systemImage: "calendar")
        case .usSubstantialPresence:
            Label("This year + ⅓ of last year + ⅙ of the year before", systemImage: "function")
        }

        if let last = status.mustLeaveBy {
            Label("Last allowed day: \(last.formatted)", systemImage: "door.left.hand.open")
                .foregroundStyle(status.maxStayFromToday <= 14 ? .orange : .primary)
        } else if status.isPresent {
            Label("Limit reached — you should not be here today", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        } else if status.maxStayFromToday >= StayEngine.horizon {
            Label("No limit in sight if you enter today", systemImage: "checkmark.circle")
        } else if status.maxStayFromToday > 0 {
            Label("Enter today and you can stay \(status.maxStayFromToday) days", systemImage: "airplane.arrival")
        } else {
            Label("You can't enter today without breaking the rule", systemImage: "xmark.octagon")
                .foregroundStyle(.red)
        }

        if let v = status.firstViolation {
            Label("Your trips break this rule on \(v.formatted)", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        }
    }
}
