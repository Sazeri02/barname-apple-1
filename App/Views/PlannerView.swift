import StayCore
import SwiftUI

/// "Can I take this trip?" — free feature, the core hook of the app.
struct PlannerView: View {
    @Environment(TripStore.self) private var store
    @Environment(Purchases.self) private var purchases

    @State private var ruleID: StayRule.ID?
    @State private var entry = Day.today().advanced(by: 30)
    @State private var exit = Day.today().advanced(by: 44)
    @State private var country = "FR"
    @State private var saved = false

    private var rule: StayRule? {
        store.rules.first { $0.id == ruleID } ?? store.rules.first
    }

    var body: some View {
        NavigationStack {
            Form {
                if let rule {
                    Section {
                        Picker("Rule", selection: Binding(get: { rule.id }, set: { ruleID = $0 })) {
                            ForEach(store.rules) { Text($0.name).tag($0.id) }
                        }
                        NavigationLink {
                            CountryPicker(selection: $country)
                        } label: {
                            LabeledContent("Destination", value: "\(Countries.flag(country)) \(Countries.name(country))")
                        }
                        DatePicker("Arrive", selection: Binding(get: { entry.date() }, set: {
                            entry = Day($0)
                            if exit < entry { exit = entry }
                        }), displayedComponents: .date)
                        DatePicker("Leave", selection: Binding(get: { exit.date() }, set: { exit = max(entry, Day($0)) }),
                                   in: entry.date()..., displayedComponents: .date)
                    } header: {
                        Text("Plan a trip")
                    }

                    if rule.isPremium && !purchases.isPro {
                        Section {
                            Button("Unlock \(rule.name) with Pro") { purchases.showPaywall = true }
                        }
                    } else {
                        result(rule)
                    }
                } else {
                    ContentUnavailableView("No rules", systemImage: "list.bullet", description: Text("Add a rule in Settings."))
                }
            }
            .navigationTitle("Planner")
            .onChange(of: ruleID) { _, _ in
                if let rule, !rule.countries.contains(country), let first = rule.countries.sorted().first { country = first }
            }
        }
    }

    @ViewBuilder private func result(_ rule: StayRule) -> some View {
        let candidate = Trip(country: country, entry: entry, exit: exit, note: "Planned")
        let engine = StayEngine(trips: store.trips + [candidate])
        let longest = StayEngine(trips: store.trips).maxStay(rule, entering: entry)
        let violation = engine.firstViolation(rule).flatMap { $0 >= entry ? $0 : nil }
        let counts = rule.countries.contains(country)

        Section("Result") {
            if !counts {
                Label("\(Countries.name(country)) doesn't count toward \(rule.name).", systemImage: "info.circle")
            } else if let violation {
                Label {
                    VStack(alignment: .leading) {
                        Text("This trip breaks the rule").bold()
                        Text("On \(violation.formatted) you'd be over the limit. Leave by \(violation.advanced(by: -1).formatted) at the latest.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
                }
            } else {
                Label {
                    VStack(alignment: .leading) {
                        Text("You're good to go").bold()
                        Text("\(candidate.length(today: .today())) days fit within \(rule.name).")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                }
            }

            if counts {
                LabeledContent("Longest stay arriving \(entry.formatted)") {
                    Text(longest >= StayEngine.horizon ? "No limit" : "\(longest) days")
                        .bold()
                        .foregroundStyle(longest == 0 ? .red : .primary)
                }
                if longest > 0, longest < StayEngine.horizon {
                    LabeledContent("Latest exit", value: entry.advanced(by: longest - 1).formatted)
                }
            }

            Button(saved ? "Saved to Trips" : "Save as Planned Trip") {
                store.upsert(candidate)
                saved = true
            }
            .disabled(saved)
            .onChange(of: [entry, exit]) { _, _ in saved = false }
            .onChange(of: country) { _, _ in saved = false }
        }
    }
}
