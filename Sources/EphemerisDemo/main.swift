import Foundation
import EphemerisKit

let solar = SolarCalculator()
let deepSky = DeepSkyCalculator()
let iso = ISO8601DateFormatter()
iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

let fixedUTC = ISO8601DateFormatter().date(from: "2026-06-21T12:00:00Z")!

let cases: [(String, GeoCoordinate, String)] = [
    ("A Tokyo", .init(latitude: 35.6895, longitude: 139.6917), "Asia/Tokyo"),
    ("C Longyearbyen", .init(latitude: 78.2232, longitude: 15.6469), "Arctic/Longyearbyen"),
    ("E McMurdo", .init(latitude: -77.8419, longitude: 166.6863), "Antarctica/McMurdo")
]

print("[Solar] Fixed UTC: 2026-06-21T12:00:00Z")
for (name, coordinate, tzid) in cases {
    let p = solar.position(at: fixedUTC, coordinate: coordinate)
    let e = solar.events(onLocalDayOf: fixedUTC, coordinate: coordinate, in: TimeZone(identifier: tzid)!)
    print("\n[\(name)] alt=\(String(format: "%.3f", p.altitude)) azi=\(String(format: "%.3f", p.azimuth)) dayType=\(e.dayType.rawValue)")
    print("rise=\(String(describing: e.rise)) set=\(String(describing: e.set)) transit=\(String(describing: e.transit))")
}

let polaris = EquatorialCoordinate(rightAscensionHours: 2.5303, declinationDegrees: 89.2641)
let nyc = GeoCoordinate(latitude: 40.7128, longitude: -74.0060)
let polarisPos = deepSky.position(at: fixedUTC, coordinate: nyc, equatorial: polaris)
let polarisEvents = deepSky.events(onLocalDayOf: fixedUTC, coordinate: nyc, equatorial: polaris, in: TimeZone(identifier: "America/New_York")!)
print("\n[DeepSky Polaris @ NYC] alt=\(String(format: "%.3f", polarisPos.horizontal.altitude)) azi=\(String(format: "%.3f", polarisPos.horizontal.azimuth)) dayType=\(polarisEvents.dayType.rawValue)")
