import StayCore
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(TripStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @Environment(\.openURL) private var openURL

    @State private var editingRule: StayRule?
    @State private var autoTrack = LocationTracker.shared.isEnabled
    @State private var alerts = Alerts.isEnabled

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if purchases.isPro {
                        Label("StayCount Pro is active", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                    } else {
                        Button { purchases.showPaywall = true } label: {
                            Label("Upgrade to StayCount Pro", systemImage: "star.fill")
                        }
                    }
                }

                Section {
                    ForEach(store.rules) { rule in
                        Button { editingRule = rule } label: {
                            HStack {
                                Text(rule.name).foregroundStyle(.primary)
                                Spacer()
                                if rule.isPremium && !purchases.isPro { Image(systemName: "lock.fill").foregroundStyle(.secondary) }
                            }
                        }
                    }
                    .onDelete { store.rules.remove(atOffsets: $0) }
                    .onMove { store.rules.move(fromOffsets: $0, toOffset: $1) }

                    Menu {
                        Button("Schengen 90/180") { store.upsert(.schengen()) }
                        Button("183-day tax residency…") { purchases.gate { editingRule = .taxResidency(country: Locale.current.region?.identifier ?? "PT") } }
                        Button("US Substantial Presence") { purchases.gate { store.upsert(.usSubstantialPresence()) } }
                        Button("Custom rule…") {
                            purchases.gate { editingRule = StayRule(name: "Custom", countries: [], kind: .rolling(window: 365, limit: 180)) }
                        }
                    } label: {
                        Label("Add Rule", systemImage: "plus")
                    }
                } header: {
                    Text("Rules")
                } footer: {
                    Text("The first rule is shown on the widget.")
                }

                Section {
                    Toggle(isOn: Binding(get: { autoTrack && purchases.isPro }, set: { on in
                        purchases.gate {
                            autoTrack = on
                            LocationTracker.shared.isEnabled = on
                        }
                    })) {
                        Label("Automatic country tracking", systemImage: "location")
                    }
                    Toggle(isOn: Binding(get: { alerts && purchases.isPro }, set: { on in
                        purchases.gate {
                            Task {
                                let granted = on ? await Alerts.requestPermission() : false
                                alerts = granted
                                Alerts.isEnabled = granted
                                Alerts.reschedule(engine: store.engine, rules: store.rules)
                            }
                        }
                    })) {
                        Label("Exit reminders", systemImage: "bell")
                    }
                } header: {
                    Text("Automation")
                } footer: {
                    Text("Tracking uses iOS's low-power significant-change location service and stores only the country per day, on this device. Choose “Always” location access so border crossings are logged while the app is closed.")
                }

                Section("Export") {
                    let export = TravelExport(trips: store.trips, rules: store.rules)
                    if purchases.isPro {
                        ShareLink(item: export, preview: SharePreview("Travel Report")) {
                            Label("PDF Travel Report", systemImage: "doc.richtext")
                        }
                        ShareLink(item: CSVExport(export: export), preview: SharePreview("Trips (CSV)")) {
                            Label("Spreadsheet (CSV)", systemImage: "tablecells")
                        }
                    } else {
                        Button { purchases.showPaywall = true } label: {
                            Label("PDF & CSV Reports", systemImage: "lock.fill")
                        }
                    }
                }

                Section("About") {
                    Button("Rate StayCount") {
                        if let url = URL(string: "itms-apps://itunes.apple.com/app/id\(Bundle.main.object(forInfoDictionaryKey: "AppStoreID") as? String ?? "")?action=write-review") {
                            openURL(url)
                        }
                    }
                    Link("Support & Feedback", destination: Links.support)
                    Link("Privacy Policy", destination: Links.privacy)
                    Link("Terms of Use", destination: Links.terms)
                    Button("Restore Purchases") { Task { await purchases.restore() } }
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }

                Section {
                    Text("StayCount is an informational tool and does not provide legal, immigration or tax advice. Rules can have exceptions (bilateral agreements, residence permits, tie-breaker rules). Always confirm with the relevant authority or a qualified advisor.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar { EditButton() }
            .sheet(item: $editingRule) { RuleEditor(rule: $0) }
        }
    }
}

struct RuleEditor: View {
    @Environment(TripStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var rule: StayRule

    private enum Kind: String, CaseIterable { case rolling = "Rolling window", yearly = "Per year", us = "US SPT" }

    private var kind: Binding<Kind> {
        Binding(get: {
            switch rule.kind {
            case .rolling: .rolling
            case .yearly: .yearly
            case .usSubstantialPresence: .us
            }
        }, set: {
            switch $0 {
            case .rolling: rule.kind = .rolling(window: 180, limit: 90)
            case .yearly: rule.kind = .yearly(limit: 183, startMonth: 1, startDay: 1)
            case .us: rule.kind = .usSubstantialPresence; rule.countries = ["US"]
            }
        })
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $rule.name)
                NavigationLink {
                    MultiCountryPicker(selection: $rule.countries)
                } label: {
                    LabeledContent("Countries", value: rule.countries.count == 1
                        ? Countries.name(rule.countries.first!) : "\(rule.countries.count)")
                }

                Section {
                    Picker("Type", selection: kind) {
                        ForEach(Kind.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)

                    switch rule.kind {
                    case let .rolling(window, limit):
                        Stepper("Max \(limit) days", value: Binding(get: { limit }, set: { rule.kind = .rolling(window: window, limit: $0) }), in: 1...window)
                        Stepper("In any \(window) days", value: Binding(get: { window }, set: { rule.kind = .rolling(window: $0, limit: min(limit, $0)) }), in: 7...1095, step: 1)
                    case let .yearly(limit, month, day):
                        Stepper("Threshold \(limit) days", value: Binding(get: { limit }, set: { rule.kind = .yearly(limit: $0, startMonth: month, startDay: day) }), in: 1...366)
                        DatePicker("Year starts", selection: Binding(
                            get: { Day(year: 2001, month: month, day: day).date() },
                            set: { let d = Day($0); rule.kind = .yearly(limit: limit, startMonth: d.month, startDay: d.day) }),
                                   displayedComponents: .date)
                    case .usSubstantialPresence:
                        Text("Days this year + ⅓ of last year + ⅙ of the year before. 183 or more (with at least 31 this year) makes you a US tax resident.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text(footer)
                }
            }
            .navigationTitle("Rule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.upsert(rule)
                        dismiss()
                    }
                    .disabled(rule.countries.isEmpty || rule.name.isEmpty)
                }
            }
        }
    }

    private var footer: String {
        switch rule.kind {
        case .rolling: "You break the rule when days present in the window ending on any day exceed the max. Schengen: 90 in 180. UK visitor guidance: 180 in 365."
        case .yearly: "You reach the threshold on the day your count hits it. Most countries use the calendar year; the UK tax year starts April 6."
        case .usSubstantialPresence: ""
        }
    }
}
