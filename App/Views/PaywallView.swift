import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(Purchases.self) private var purchases
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var error: String?

    private let features: [(String, String, String)] = [
        ("location.fill", "Automatic tracking", "Logs the country you're in, even when the app is closed."),
        ("bell.badge.fill", "Exit alerts", "Reminders 14, 7 and 1 day before your last allowed day."),
        ("building.columns.fill", "Tax & custom rules", "183-day residency, US Substantial Presence, any limit you need."),
        ("doc.richtext.fill", "PDF & CSV reports", "Proof of your travel days for border checks and your accountant."),
        ("square.grid.2x2.fill", "Home & Lock Screen widgets", "Days left, always visible."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(.indigo.gradient)
                        Text("StayCount Pro").font(.largeTitle.bold())
                        Text("An overstay can mean fines and an entry ban. A missed tax day can cost thousands.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(features, id: \.1) { icon, title, detail in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: icon)
                                    .foregroundStyle(.indigo)
                                    .frame(width: 28)
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(title).bold()
                                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 12) {
                        if let yearly = purchases.yearly {
                            purchaseButton(yearly, title: trialTitle(yearly), subtitle: "\(yearly.displayPrice) per year, cancel anytime", prominent: true)
                        }
                        if let lifetime = purchases.lifetime {
                            purchaseButton(lifetime, title: "Lifetime — \(lifetime.displayPrice)", subtitle: "One-time purchase", prominent: false)
                        }
                        if purchases.products.isEmpty {
                            ProgressView().task { await purchases.loadProducts() }
                        }
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                    }

                    VStack(spacing: 8) {
                        Button("Restore Purchases") {
                            Task {
                                busy = true
                                await purchases.restore()
                                busy = false
                                if purchases.isPro { dismiss() }
                            }
                        }
                        .font(.footnote)
                        HStack(spacing: 16) {
                            Link("Terms of Use", destination: Links.terms)
                            Link("Privacy Policy", destination: Links.privacy)
                        }
                        .font(.footnote)
                        Text("Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period. Manage them in your App Store account settings.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .disabled(busy)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(.secondary) }
                        .accessibilityLabel("Close")
                }
            }
        }
    }

    private func trialTitle(_ p: Product) -> String {
        guard purchases.isTrialEligible, let offer = p.subscription?.introductoryOffer, offer.paymentMode == .freeTrial
        else { return "Yearly — \(p.displayPrice)" }
        let perUnit: Int
        switch offer.period.unit {
        case .week: perUnit = 7
        case .month: perUnit = 30
        case .year: perUnit = 365
        default: perUnit = 1
        }
        let days = offer.period.value * perUnit
        return "Start \(days)-day free trial"
    }

    @ViewBuilder
    private func purchaseButton(_ product: Product, title: String, subtitle: String, prominent: Bool) -> some View {
        let button = Button {
            Task {
                busy = true
                defer { busy = false }
                do {
                    if try await purchases.buy(product) { dismiss() }
                } catch {
                    self.error = error.localizedDescription
                }
            }
        } label: {
            VStack(spacing: 2) {
                Text(title).bold()
                Text(subtitle).font(.caption).opacity(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .controlSize(.large)
        if prominent { button.buttonStyle(.borderedProminent) } else { button.buttonStyle(.bordered) }
    }
}

enum Links {
    // Update after publishing the docs/ folder with GitHub Pages (see README).
    static let site = URL(string: "https://mirzotipi-wq.github.io/barname-apple-1/")!
    static let privacy = URL(string: "https://mirzotipi-wq.github.io/barname-apple-1/privacy.html")!
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let support = URL(string: "https://mirzotipi-wq.github.io/barname-apple-1/support.html")!
}
