import CoreLocation
import StayCore

/// Records the country you're in using the low-power significant-change service.
/// iOS relaunches the app in the background on big moves (e.g. crossing a border),
/// so trips are logged even when the app isn't open. Nothing leaves the device
/// except Apple's own reverse-geocoding lookup.
@MainActor
final class LocationTracker: NSObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()
    static let enabledKey = "autoTrack"

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    var onCountry: ((String, Day) -> Void)?

    var isEnabled: Bool {
        get { Shared.defaults.bool(forKey: Self.enabledKey) }
        set {
            Shared.defaults.set(newValue, forKey: Self.enabledKey)
            newValue ? start() : stop()
        }
    }

    var authorization: CLAuthorizationStatus { manager.authorizationStatus }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func resumeIfEnabled() { if isEnabled { start() } }

    private func start() {
        if manager.authorizationStatus == .notDetermined || manager.authorizationStatus == .authorizedWhenInUse {
            manager.requestAlwaysAuthorization()
        }
        manager.startMonitoringSignificantLocationChanges()
        manager.requestLocation()
    }

    private func stop() { manager.stopMonitoringSignificantLocationChanges() }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in await self.handle(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            if self.isEnabled, [.authorizedAlways, .authorizedWhenInUse].contains(manager.authorizationStatus) {
                manager.requestLocation()
            }
        }
    }

    private func handle(_ location: CLLocation) async {
        guard let code = try? await geocoder.reverseGeocodeLocation(location).first?.isoCountryCode else { return }
        onCountry?(code, Day(location.timestamp))
    }
}
