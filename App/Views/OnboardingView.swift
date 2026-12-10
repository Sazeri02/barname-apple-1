import StayCore
import SwiftUI

struct OnboardingView: View {
    @Environment(TripStore.self) private var store
    @Environment(Purchases.self) private var purchases
    @AppStorage("onboarded") private var onboarded = false

    @State private var schengen = true
    @State private var tax = false
    @State private var taxCountry = Locale.current.region?.identifier ?? "PT"
    @State private var us = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "globe.europe.africa.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.indigo)
                        Text("Never overstay.\nNever become tax resident by accident.")
                            .font(.title2.bold())
                        Text("StayCount counts your days abroad against visa and tax rules, warns you before a limit, and tells you exactly how long you can stay.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }

                Section("What do you need to track?") {
                    Toggle(isOn: $schengen) {
                        Label("Schengen 90/180 rule", systemImage: "eurosign.circle")
                    }
                    Toggle(isOn: $tax) {
                        Label("183-day tax residency", systemImage: "building.columns")
                    }
                    if tax {
                        NavigationLink {
                            CountryPicker(selection: $taxCountry)
                        } label: {
                            LabeledContent("Country", value: "\(Countries.flag(taxCountry)) \(Countries.name(taxCountry))")
                        }
                    }
                    Toggle(isOn: $us) {
                        Label("US Substantial Presence Test", systemImage: "flag")
                    }
                }

                Section {
                    Button(action: finish) {
                        Text("Continue").frame(maxWidth: .infinity).bold()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    Text("Your travel data stays on your iPhone. No account needed.")
                }
            }
        }
        .interactiveDismissDisabled()
    }

    private func finish() {
        var rules: [StayRule] = []
        if schengen { rules.append(.schengen()) }
        if tax { rules.append(.taxResidency(country: taxCountry)) }
        if us { rules.append(.usSubstantialPresence()) }
        store.rules = rules.isEmpty ? [.schengen()] : rules
        onboarded = true
        if !purchases.isPro { purchases.showPaywall = true }
    }
}
