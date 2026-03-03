import Foundation
import XCTest
@testable import EphemerisKit

final class SolarSystemObjectCalculatorTests: XCTestCase {
    private let calculator = SolarSystemObjectCalculator()

    private lazy var iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    func testSunPositionAndEventAvailable() {
        let date = iso.date(from: "2026-06-21T12:00:00Z")!
        let tokyo = GeoCoordinate(latitude: 35.6895, longitude: 139.6917)
        let tz = TimeZone(identifier: "Asia/Tokyo")!

        let p = calculator.position(of: .sun, at: date, coordinate: tokyo)
        XCTAssertNotNil(p)
        XCTAssertNotNil(p?.declination)
        XCTAssertNotNil(p?.equationOfTimeMinutes)
        XCTAssertNil(p?.equatorial)
        XCTAssertTrue((-90.0...90.0).contains(p!.horizontal.altitude))
        XCTAssertTrue((0.0...360.0).contains(p!.horizontal.azimuth))

        let e = calculator.events(of: .sun, onLocalDayOf: date, coordinate: tokyo, in: tz)
        XCTAssertNotNil(e)
        XCTAssertEqual(e?.dayType, .normal)
    }

    func testPlanetPositionAndEventAvailable() {
        let date = iso.date(from: "2026-06-21T12:00:00Z")!
        let tokyo = GeoCoordinate(latitude: 35.6895, longitude: 139.6917)
        let tz = TimeZone(identifier: "Asia/Tokyo")!

        let p = calculator.position(of: .mars, at: date, coordinate: tokyo)
        XCTAssertNotNil(p)
        XCTAssertNotNil(p?.equatorial)
        XCTAssertTrue((-90.0...90.0).contains(p!.horizontal.altitude))
        XCTAssertTrue((0.0...360.0).contains(p!.horizontal.azimuth))

        let e = calculator.events(of: .mars, onLocalDayOf: date, coordinate: tokyo, in: tz)
        XCTAssertNotNil(e)
    }

    func testEarthReturnsNilByDefinition() {
        let date = iso.date(from: "2026-06-21T12:00:00Z")!
        let tokyo = GeoCoordinate(latitude: 35.6895, longitude: 139.6917)
        let tz = TimeZone(identifier: "Asia/Tokyo")!

        XCTAssertNil(calculator.position(of: .earth, at: date, coordinate: tokyo))
        XCTAssertNil(calculator.altitude(of: .earth, at: date, coordinate: tokyo))
        XCTAssertNil(calculator.azimuth(of: .earth, at: date, coordinate: tokyo))
        XCTAssertNil(calculator.direction(of: .earth, at: date, coordinate: tokyo))
        XCTAssertNil(calculator.events(of: .earth, onLocalDayOf: date, coordinate: tokyo, in: tz))
    }
}
