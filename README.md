# StayCount: Schengen & Tax Day Counter (iOS)

StayCount counts your days abroad against visa and tax rules. It covers the Schengen 90/180 rule, 183-day tax residency, the US Substantial Presence Test and any custom limit. It tells you how many days you have left and the last day you can stay, and warns you before you go over.

- **Free:** Schengen tracking, unlimited trips, and the trip planner ("can I take this trip?").
- **Pro:** automatic country tracking, exit reminders, tax and custom rules, PDF/CSV reports, and widgets.
  - Yearly: **$24.99** with a 7-day free trial.
  - Lifetime: **$59.99**.
- No account, no server and no analytics. Data stays on the device, so you have no running costs and a privacy label of "Data Not Collected".

## Why this app (the research)

| Evidence | Source |
|---|---|
| Travel-day trackers earn money even when they're weak. TrackingDays is estimated at **~$5K/month** with a **1.8★** rating. | [Adapty paywall library](https://adapty.io/paywall-library/trackingdays/) |
| A tiny new entrant (Country Days Count, Dec 2025) had **72 paying subs** within months. Its price was too low. | [TrustMRR](https://trustmrr.com/startup/country-days-count) |
| Mistakes are expensive, so people will pay. An overstay can bring fines and entry bans. A missed 183rd day can make you tax resident. Since 2025, EES has recorded every Schengen border crossing biometrically, so overstays are now detected automatically. | — |
| The median subscription app converts **~2%** of downloads to paid. Hard or upfront paywalls convert far better (~10%). Utilities have a low incumbent quality bar. | [RevenueCat SOSA 2026](https://www.revenuecat.com/state-of-subscription-apps) |
| Free web "Schengen calculator" searches are a large, high-intent funnel. `docs/` is that funnel. | — |

**The $200/month math.** Apple's Small Business Program takes 15%, so you need about $235 gross a month. Example mix: **5 lifetime + 4 yearly sales a month** is about $217 + $85 net ≈ $300 in the first months. Yearly renewals then stack on top from year 2. At a 3% download-to-paid rate, that is about **300 downloads/month (10/day)**. That is realistic for the "schengen calculator / 90 180" keywords plus the free web calculator.

Nobody can guarantee revenue. The risk is distribution, not the code, so the launch plan below matters as much as the app.

## Project layout

```
StayCore/   Pure Swift package: day math + rule engine + unit tests (the part that must be right)
App/        SwiftUI app (iOS 17+): Status, Trips, Planner, Settings, Paywall, Onboarding
Widget/     WidgetKit extension (Home + Lock Screen)
Shared/     Code shared by app and widget (App Group storage)
docs/       GitHub Pages site: free web Schengen calculator, privacy policy, support page
project.yml XcodeGen spec (the .xcodeproj is generated, not committed)
```

On every push, CI (`.github/workflows/ios.yml`) runs on a macOS runner and:

- runs the StayCore tests;
- builds the app and widget;
- launches the app in an iPhone Pro Max simulator, checks that each screen stays running, and saves screenshots. Download them as the **screenshots** artifact on the Actions run page.

Debug builds have a demo mode for App Store screenshots. Pass the launch arguments `-demo -onboarded YES -tab 0` (0–3 picks the tab) in Xcode → Scheme → Run → Arguments.

## Build and run (Mac)

```bash
brew install xcodegen
```

```bash
xcodegen generate && open StayCount.xcodeproj
```

Run the `StayCount` scheme. Purchases work in the simulator through `App/StayCount.storekit`, with no App Store Connect setup needed.

## Ship it: checklist

1. **Apple Developer Program** ($99/yr) at developer.apple.com. Then enroll in the **App Store Small Business Program** (15% fee instead of 30%).
2. In `project.yml`, set `DEVELOPMENT_TEAM`, `BUNDLE_ID` (e.g. `com.yourname.staycount`) and `APP_GROUP` (`group.com.yourname.staycount`). Then run `xcodegen generate`.
3. In the developer portal, create the App ID with the **App Groups** capability, using the same group for the app and for `BUNDLE_ID.widget`. Xcode's automatic signing can do this for you.
4. **App Store Connect → new app.** Then create:
   - Subscription group "StayCount Pro" with an auto-renewable subscription `staycount.pro.yearly`: 1 year, $24.99, introductory offer = 1-week free trial.
   - Non-consumable `staycount.pro.lifetime`: $59.99.
   - Sign the Paid Apps agreement and fill in banking and tax details, or products won't load.
5. **Website.** Enable GitHub Pages for this repo (Settings → Pages → branch `main`, folder `/docs`). Replace `SUPPORT_EMAIL` in `docs/support.html`. If the URL differs from the one in `App/Views/PaywallView.swift` (`Links`), update it. After the app is live, replace `APP_STORE_URL` and `YOUR_APP_ID` in `docs/index.html`, and set `AppStoreID` in `project.yml`.
6. **Privacy label:** "Data Not Collected". Age rating: 4+. Category: **Travel** (secondary: Finance).
7. **Review notes** (paste into App Review Information): "Location 'Always' is optional. It powers automatic country tracking via the significant-change service so border crossings are logged while the app is closed. Only the country code per day is stored, on device. Pro features can be tested with sandbox purchases."
8. Archive in Xcode (Product → Archive) → Distribute → App Store Connect. Use the simulator for screenshots (6.9" and 6.5" iPhone): Status card, Planner result, Trips list, Paywall features, Widget.

## App Store metadata (ASO)

- **Name (30):** `StayCount: Schengen 90/180`
- **Subtitle (30):** `Visa & Tax Residency Days`
- **Keywords (100):** `schengen,calculator,90,180,visa,days,tracker,tax,residency,183,nomad,travel,overstay,counter,eu,ees`
- **Promotional text:** "EES now records every Schengen border crossing. Know your exact days left before the border guard does."
- **Description (first lines matter):**

  > Know exactly how many days you can stay. StayCount counts your days in the Schengen Area and any country against the 90/180 rule and 183-day tax residency, and warns you before you overstay.
  >
  > • Days left and your last allowed day, always up to date
  > • Trip planner: check any future trip before you book
  > • Automatic country tracking (Pro): no more manual logging
  > • Exit reminders 14, 7 and 1 day before your limit (Pro)
  > • 183-day tax residency, US Substantial Presence Test, custom rules (Pro)
  > • PDF & CSV travel reports for border checks and your accountant (Pro)
  > • Home & Lock Screen widgets (Pro)
  > • Private: no account, no tracking, data stays on your iPhone
  >
  > Informational tool, not legal or tax advice.

## Launch plan (distribution is the hard part)

1. **Week 1:** publish the GitHub Pages calculator. Submit it to Google Search Console. It targets "schengen calculator 90/180", a high-volume, high-intent query, and every visitor sees the App Store CTA.
2. **Communities.** Answer real questions, with a link only where it is allowed:
   - r/digitalnomad, r/expats, r/schengen, r/IWantOut, r/TravelHacks
   - Facebook groups for "Americans in Europe", "Digital Nomads Europe" and long-term EU travel
3. **Product Hunt + Indie Hackers launch.** "Privacy-first Schengen & tax day counter, no account".
4. **Ask for ratings at a happy moment.** The app already calls `requestReview` after the 3rd trip is saved. Ratings drive ASO.
5. **Localize the store listing.** German, Spanish, Portuguese and Turkish (big non-EU traveller groups). Store metadata localization is free and multiplies keyword coverage.
6. **After 2–4 weeks, check App Store Connect.** If download-to-trial is below 5%, test a stronger paywall: no close button for 3 seconds, or a monthly $4.99 option.

## Roadmap ideas (only after revenue validates)

Photo-library import of past trips, iCloud sync, UK 180/365 preset, residence-permit exemptions, more languages.

## Disclaimer

StayCount is informational and is not legal, immigration or tax advice.
