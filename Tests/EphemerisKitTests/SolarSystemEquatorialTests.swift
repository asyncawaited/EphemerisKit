import Foundation
import XCTest
@testable import EphemerisKit

final class SolarSystemEquatorialTests: XCTestCase {
    private let calculator = SolarSystemEquatorialCalculator()
    private let deepSky = DeepSkyCalculator()

    private lazy var iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    func testAllBodiesProduceFiniteValidRanges() {
        let date = iso.date(from: "2026-06-21T12:00:00Z")!

        for body in SolarSystemBody.allCases {
            let eq = calculator.equatorialCoordinate(for: body, at: date)
            XCTAssertTrue(eq.rightAscensionHours.isFinite, "RA must be finite for \(body)")
            XCTAssertTrue(eq.declinationDegrees.isFinite, "Dec must be finite for \(body)")
            XCTAssertTrue((0.0...24.0).contains(eq.rightAscensionHours), "RA out of range for \(body)")
            XCTAssertTrue((-90.0...90.0).contains(eq.declinationDegrees), "Dec out of range for \(body)")
        }
    }

    func testDayToDayMotionReasonable() {
        let d0 = iso.date(from: "2026-06-21T00:00:00Z")!
        let d1 = iso.date(from: "2026-06-22T00:00:00Z")!

        for body in SolarSystemBody.allCases {
            let p0 = calculator.equatorialCoordinate(for: body, at: d0)
            let p1 = calculator.equatorialCoordinate(for: body, at: d1)
            let raDeltaDeg = wrappedDeltaDegrees((p1.rightAscensionHours - p0.rightAscensionHours) * 15.0)
            let decDeltaDeg = abs(p1.declinationDegrees - p0.declinationDegrees)

            let raLimit = (body == .earthsMoon) ? 20.0 : 3.0
            let decLimit = (body == .earthsMoon) ? 10.0 : 2.0

            XCTAssertLessThanOrEqual(raDeltaDeg, raLimit, "RA daily jump too large for \(body)")
            XCTAssertLessThanOrEqual(decDeltaDeg, decLimit, "Dec daily jump too large for \(body)")
        }
    }

    func testCoordinatesCanBeUsedByDeepSkyCalculator() {
        let date = iso.date(from: "2026-09-15T12:00:00Z")!
        let location = GeoCoordinate(latitude: 35.6895, longitude: 139.6917)
        let tz = TimeZone(identifier: "Asia/Tokyo")!

        for body in SolarSystemBody.allCases {
            let eq = calculator.equatorialCoordinate(for: body, at: date)
            let alt = deepSky.altitude(at: date, coordinate: location, equatorial: eq)
            let az = deepSky.azimuth(at: date, coordinate: location, equatorial: eq)
            let events = deepSky.events(onLocalDayOf: date, coordinate: location, equatorial: eq, in: tz)

            XCTAssertTrue(alt.isFinite, "Altitude must be finite for \(body)")
            XCTAssertTrue(az.isFinite, "Azimuth must be finite for \(body)")
            XCTAssertTrue((-90.0...90.0).contains(alt), "Altitude range invalid for \(body)")
            XCTAssertTrue((0.0...360.0).contains(az), "Azimuth range invalid for \(body)")
            XCTAssertNotEqual(events.dayType, .polarNight, "Tokyo should not be perpetual below horizon for \(body)")
        }
    }

    private func wrappedDeltaDegrees(_ delta: Double) -> Double {
        let d = abs(delta).truncatingRemainder(dividingBy: 360.0)
        return min(d, 360.0 - d)
    }
}
