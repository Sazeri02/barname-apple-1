import StayCore
import StoreKit
import SwiftUI

struct TripsView: View {
    @Environment(TripStore.self) private var store
    @State private var editing: Trip?

    var body: some View {
        NavigationStack {
            List {
                let today = Day.today()
                let byYear = Dictionary(grouping: store.sortedTrips) { $0.entry.year }
                ForEach(byYear.keys.sorted(by: >), id: \.self) { year in
                    Section(String(year)) {
                        ForEach(byYear[year]!) { trip in
                            Button { editing = trip } label: { TripRow(trip: trip, today: today) }
                                .foregroundStyle(.primary)
                        }
                        .onDelete { offsets in
                            for i in offsets { store.delete(byYear[year]![i]) }
                        }
                    }
                }
            }
            .overlay {
                if store.trips.isEmpty {
                    ContentUnavailableView("No trips", systemImage: "airplane",
                                           description: Text("Tap + to add a past, current or planned trip."))
                }
            }
            .navigationTitle("Trips")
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

struct TripRow: View {
    let trip: Trip
    let today: Day

    var body: some View {
        HStack(spacing: 12) {
            Text(Countries.flag(trip.country)).font(.title)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(Countries.name(trip.country)).font(.headline)
                    if trip.entry > today {
                        badge("Planned", .blue)
                    } else if trip.isOngoing {
                        badge("Now", .green)
                    }
                }
                Text("\(trip.entry.formatted) – \(trip.exit?.formatted ?? "present")")
                    .font(.subheadline).foregroundStyle(.secondary)
                if !trip.note.isEmpty {
                    Text(trip.note).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
            Text("\(trip.length(today: today))d")
                .font(.headline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text).font(.caption2.bold())
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(color.opacity(0.15), in: .capsule)
            .foregroundStyle(color)
    }
}

struct TripEditor: View {
    @Environment(TripStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview

    @State var trip: Trip

    private var isNew: Bool { !store.trips.contains { $0.id == trip.id } }

    var body: some View {
        NavigationStack {
            Form {
                NavigationLink {
                    CountryPicker(selection: $trip.country)
                } label: {
                    LabeledContent("Country", value: "\(Countries.flag(trip.country)) \(Countries.name(trip.country))")
                }

                DatePicker("Entry", selection: dayBinding(\.entry), displayedComponents: .date)

                Toggle("Still there", isOn: Binding(
                    get: { trip.exit == nil },
                    set: { trip.exit = $0 ? nil : max(trip.entry, .today()) }))

                if trip.exit != nil {
                    DatePicker("Exit", selection: Binding(
                        get: { (trip.exit ?? trip.entry).date() },
                        set: { trip.exit = max(trip.entry, Day($0)) }),
                               in: trip.entry.date()..., displayedComponents: .date)
                }

                TextField("Note (optional)", text: $trip.note)

                Section {
                    LabeledContent("Days counted", value: "\(trip.length(today: .today()))")
                } footer: {
                    Text("Entry and exit days both count as full days. Add future dates to plan a trip.")
                }

                if !isNew {
                    Button("Delete Trip", role: .destructive) {
                        store.delete(trip)
                        dismiss()
                    }
                }
            }
            .navigationTitle(isNew ? "New Trip" : "Edit Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let wasNew = isNew
                        store.upsert(trip)
                        if wasNew, store.trips.count == 3 { requestReview() }
                        dismiss()
                    }
                }
            }
        }
    }

    private func dayBinding(_ key: WritableKeyPath<Trip, Day>) -> Binding<Date> {
        Binding(get: { trip[keyPath: key].date() }, set: {
            trip[keyPath: key] = Day($0)
            if let exit = trip.exit, exit < trip.entry { trip.exit = trip.entry }
        })
    }
}

struct CountryPicker: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private static let all = Countries.all()

    var body: some View {
        List(Self.all.filter { query.isEmpty || Countries.name($0).localizedCaseInsensitiveContains(query) || $0 == query.uppercased() },
             id: \.self) { code in
            Button {
                selection = code
                dismiss()
            } label: {
                HStack {
                    Text("\(Countries.flag(code))  \(Countries.name(code))").foregroundStyle(.primary)
                    Spacer()
                    if code == selection { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        .navigationTitle("Country")
    }
}

struct MultiCountryPicker: View {
    @Binding var selection: Set<String>
    @State private var query = ""

    private static let all = Countries.all()

    var body: some View {
        List {
            Section {
                Button("Select Schengen Area") { selection.formUnion(Countries.schengen) }
                Button("Clear", role: .destructive) { selection.removeAll() }
            }
            Section("\(selection.count) selected") {
                ForEach(Self.all.filter { query.isEmpty || Countries.name($0).localizedCaseInsensitiveContains(query) }, id: \.self) { code in
                    Button {
                        if selection.contains(code) { selection.remove(code) } else { selection.insert(code) }
                    } label: {
                        HStack {
                            Text("\(Countries.flag(code))  \(Countries.name(code))").foregroundStyle(.primary)
                            Spacer()
                            if selection.contains(code) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                    }
                }
            }
        }
        .searchable(text: $query)
        .navigationTitle("Countries")
    }
}
