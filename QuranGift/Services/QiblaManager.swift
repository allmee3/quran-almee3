import CoreLocation
import Observation

/// إحداثيات الكعبة المشرفة
private let kaaba = CLLocationCoordinate2D(latitude: 21.4225, longitude: 39.8262)

/// يحسب اتجاه القبلة من موقع الجوال، ويقرأ اتجاه البوصلة
@MainActor
@Observable
final class QiblaManager: NSObject, CLLocationManagerDelegate {
    private(set) var heading: Double = 0
    private(set) var qiblaBearing: Double?
    private(set) var city: String?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var needsCalibration = false
    let headingAvailable = CLLocationManager.headingAvailable()

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    @ObservationIgnored private var lastGeocoded: CLLocation?


    override init() {
        super.init()
        authorization = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.headingFilter = 1
    }

    var isDenied: Bool { authorization == .denied || authorization == .restricted }

    /// الفرق بين اتجاه القبلة واتجاه الجوال (بالدرجات، من ‎-180 إلى 180)
    var offset: Double? {
        guard let qiblaBearing else { return nil }
        var d = (qiblaBearing - heading).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    func start() {
        if authorization == .notDetermined {
            manager.requestWhenInUseAuthorization()
            return
        }
        guard !isDenied else { return }
        manager.startUpdatingLocation()
        if headingAvailable { manager.startUpdatingHeading() }
    }

    func stop() {
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
    }

    nonisolated static func bearing(from c: CLLocationCoordinate2D) -> Double {
        let lat1 = c.latitude * .pi / 180
        let lat2 = kaaba.latitude * .pi / 180
        let dLon = (kaaba.longitude - c.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let deg = atan2(y, x) * 180 / .pi
        return (deg + 360).truncatingRemainder(dividingBy: 360)
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            self.authorization = status
            if status == .authorizedWhenInUse || status == .authorizedAlways { self.start() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let bearing = Self.bearing(from: location.coordinate)
        MainActor.assumeIsolated {
            self.qiblaBearing = bearing
            self.reverseGeocode(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        let accuracy = newHeading.headingAccuracy
        MainActor.assumeIsolated {
            self.heading = value
            self.needsCalibration = accuracy < 0 || accuracy > 25
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { true }

    private func reverseGeocode(_ location: CLLocation) {
        if let last = lastGeocoded, last.distance(from: location) < 2000 { return }
        lastGeocoded = location
        geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "ar")) { placemarks, _ in
            let place = placemarks?.first
            let name = [place?.locality, place?.country].compactMap { $0 }.joined(separator: "، ")
            Task { @MainActor in self.city = name.isEmpty ? nil : name }
        }
    }
}
