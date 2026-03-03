import Foundation
import XCTest
@testable import EphemerisKit

final class SolarSystemReferenceTests: XCTestCase {
    private let calculator = SolarCalculator()

    func testReferenceEventsFixture() throws {
        let fixtures = try loadFixtures()
        let localDateFormatter = DateFormatter()
        localDateFormatter.calendar = Calendar(identifier: .gregorian)
        localDateFormatter.dateFormat = "yyyy-MM-dd"

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        iso.timeZone = TimeZone(secondsFromGMT: 0)

        for fixture in fixtures {
            guard let timeZone = TimeZone(identifier: fixture.timeZoneID) else {
                XCTFail("Unknown timezone: \(fixture.timeZoneID)")
                continue
            }

            localDateFormatter.timeZone = timeZone
            guard let localDate = localDateFormatter.date(from: fixture.localDate) else {
                XCTFail("Invalid local date: \(fixture.localDate)")
                continue
            }

            let coordinate = GeoCoordinate(latitude: fixture.latitude, longitude: fixture.longitude)
            let events = calculator.events(onLocalDayOf: localDate, coordinate: coordinate, in: timeZone)

            XCTAssertEqual(events.dayType.rawValue, fixture.expectedDayType.rawValue, "dayType mismatch for \(fixture.id)")

            let tolerance = toleranceSeconds(for: events.dayType)
            if let expectedRise = fixture.expectedSunriseUTC {
                guard let expected = iso.date(from: expectedRise) else { XCTFail("Invalid expected sunrise") ; continue }
                guard let actual = events.rise else { XCTFail("Missing rise for \(fixture.id)"); continue }
                XCTAssertLessThanOrEqual(abs(actual.timeIntervalSince(expected)), tolerance, "rise mismatch for \(fixture.id)")
            } else {
                XCTAssertNil(events.rise, "Expected nil rise for \(fixture.id)")
            }

            if let expectedSet = fixture.expectedSunsetUTC {
                guard let expected = iso.date(from: expectedSet) else { XCTFail("Invalid expected sunset") ; continue }
                guard let actual = events.set else { XCTFail("Missing set for \(fixture.id)"); continue }
                XCTAssertLessThanOrEqual(abs(actual.timeIntervalSince(expected)), tolerance, "set mismatch for \(fixture.id)")
            } else {
                XCTAssertNil(events.set, "Expected nil set for \(fixture.id)")
            }
        }
    }

    func testConvenienceAPIsMatchPosition() {
        let iso = ISO8601DateFormatter()
        let date = iso.date(from: "2026-06-21T12:00:00Z")!
        let coordinate = GeoCoordinate(latitude: 35.6895, longitude: 139.6917)

        let p = calculator.position(at: date, coordinate: coordinate)
        XCTAssertEqual(calculator.altitude(at: date, coordinate: coordinate), p.altitude, accuracy: 1e-12)
        XCTAssertEqual(calculator.azimuth(at: date, coordinate: coordinate), p.azimuth, accuracy: 1e-12)

        let hz = calculator.horizontalCoordinates(at: date, coordinate: coordinate)
        XCTAssertEqual(hz.altitude, p.altitude, accuracy: 1e-12)
        XCTAssertEqual(hz.azimuth, p.azimuth, accuracy: 1e-12)
    }

    func testCompassDirectionMapping() {
        XCTAssertEqual(calculator.direction(fromAzimuth: 0, resolution: .four), .north)
        XCTAssertEqual(calculator.direction(fromAzimuth: 135, resolution: .four), .south)
        XCTAssertEqual(calculator.direction(fromAzimuth: 315, resolution: .eight), .northWest)
        XCTAssertEqual(calculator.direction(fromAzimuth: .nan, resolution: .eight), .north)
    }

    func testValidatedGeoCoordinate() {
        XCTAssertNotNil(GeoCoordinate(validatedLatitude: 10, longitude: 20))
        XCTAssertNil(GeoCoordinate(validatedLatitude: .nan, longitude: 20))
        XCTAssertNil(GeoCoordinate(validatedLatitude: 100, longitude: 20))
    }

    func testObserverAltitudeChangesSunrise() {
        let tz = TimeZone(identifier: "Asia/Tokyo")!
        let localDate = ISO8601DateFormatter().date(from: "2026-06-21T00:00:00Z")!
        let seaLevel = GeoCoordinate(latitude: 35.6895, longitude: 139.6917, altitudeMeters: 0)
        let high = GeoCoordinate(latitude: 35.6895, longitude: 139.6917, altitudeMeters: 3000)

        let seaEvents = calculator.events(onLocalDayOf: localDate, coordinate: seaLevel, in: tz)
        let highEvents = calculator.events(onLocalDayOf: localDate, coordinate: high, in: tz)

        XCTAssertEqual(seaEvents.dayType, .normal)
        XCTAssertEqual(highEvents.dayType, .normal)
        XCTAssertNotNil(seaEvents.rise)
        XCTAssertNotNil(highEvents.rise)
        XCTAssertNotNil(seaEvents.set)
        XCTAssertNotNil(highEvents.set)

        // Higher altitude should see sunrise earlier and sunset later.
        XCTAssertLessThan(highEvents.rise!, seaEvents.rise!)
        XCTAssertGreaterThan(highEvents.set!, seaEvents.set!)
    }

    private func toleranceSeconds(for dayType: DayType) -> TimeInterval {
        switch dayType {
        case .normal: return 8 * 60
        case .riseOnly, .setOnly: return 2 * 60 * 60
        case .polarDay, .polarNight: return 0
        }
    }

    private func loadFixtures() throws -> [ReferenceFixture] {
        let url = Bundle.module.url(forResource: "reference_events", withExtension: "json")!
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([ReferenceFixture].self, from: data)
    }
}

private struct ReferenceFixture: Decodable {
    let id: String
    let latitude: Double
    let longitude: Double
    let localDate: String
    let timeZoneID: String
    let expectedSunriseUTC: String?
    let expectedSunsetUTC: String?
    let expectedDayType: DayType
}
