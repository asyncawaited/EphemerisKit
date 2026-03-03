import Foundation
import XCTest
@testable import EphemerisKit

final class DeepSkyTests: XCTestCase {
    private let calculator = DeepSkyCalculator()

    func testPolarisAlwaysAboveInNYC() {
        let nyc = GeoCoordinate(latitude: 40.7128, longitude: -74.0060)
        let polaris = EquatorialCoordinate(rightAscensionHours: 2.5303, declinationDegrees: 89.2641)
        let date = ISO8601DateFormatter().date(from: "2026-06-21T12:00:00Z")!
        let events = calculator.events(onLocalDayOf: date, coordinate: nyc, equatorial: polaris, in: TimeZone(identifier: "America/New_York")!)

        XCTAssertEqual(events.dayType, .polarDay)
        XCTAssertNil(events.rise)
        XCTAssertNil(events.set)
    }

    func testAcruxAlwaysBelowInNYC() {
        let nyc = GeoCoordinate(latitude: 40.7128, longitude: -74.0060)
        let acrux = EquatorialCoordinate(rightAscensionHours: 12.4433, declinationDegrees: -63.0991)
        let date = ISO8601DateFormatter().date(from: "2026-06-21T12:00:00Z")!
        let events = calculator.events(onLocalDayOf: date, coordinate: nyc, equatorial: acrux, in: TimeZone(identifier: "America/New_York")!)

        XCTAssertEqual(events.dayType, .polarNight)
        XCTAssertNil(events.rise)
        XCTAssertNil(events.set)
    }

    func testSiriusHasRiseAndSetInNYC() {
        let nyc = GeoCoordinate(latitude: 40.7128, longitude: -74.0060)
        let sirius = EquatorialCoordinate(rightAscensionHours: 6.7525, declinationDegrees: -16.7161)
        let date = ISO8601DateFormatter().date(from: "2026-01-15T12:00:00Z")!
        let events = calculator.events(onLocalDayOf: date, coordinate: nyc, equatorial: sirius, in: TimeZone(identifier: "America/New_York")!)

        XCTAssertEqual(events.dayType, .normal)
        XCTAssertNotNil(events.rise)
        XCTAssertNotNil(events.set)
    }

    func testPositionRanges() {
        let shanghai = GeoCoordinate(latitude: 31.2304, longitude: 121.4737)
        let betelgeuse = EquatorialCoordinate(rightAscensionHours: 5.9195, declinationDegrees: 7.4071)
        let date = ISO8601DateFormatter().date(from: "2026-03-21T00:00:00Z")!

        let p = calculator.position(at: date, coordinate: shanghai, equatorial: betelgeuse)
        XCTAssertTrue((-90.0...90.0).contains(p.horizontal.altitude))
        XCTAssertTrue((0.0...360.0).contains(p.horizontal.azimuth))
        XCTAssertTrue((-180.0...180.0).contains(p.hourAngle))
        XCTAssertTrue((0.0...360.0).contains(p.localSiderealTime))
    }

    func testInputReferenceFrameAffectsPosition() {
        let date = ISO8601DateFormatter().date(from: "2050-06-21T12:00:00Z")!
        let nyc = GeoCoordinate(latitude: 40.7128, longitude: -74.0060)
        let j2000Star = EquatorialCoordinate(rightAscensionHours: 10.0, declinationDegrees: 20.0)

        let j2000Calc = DeepSkyCalculator(configuration: .init(inputReferenceFrame: .j2000))
        let ofDateCalc = DeepSkyCalculator(configuration: .init(inputReferenceFrame: .ofDate))

        let pJ2000 = j2000Calc.position(at: date, coordinate: nyc, equatorial: j2000Star)
        let pOfDate = ofDateCalc.position(at: date, coordinate: nyc, equatorial: j2000Star)

        let deltaAlt = abs(pJ2000.horizontal.altitude - pOfDate.horizontal.altitude)
        let deltaAz = abs(pJ2000.horizontal.azimuth - pOfDate.horizontal.azimuth)
        XCTAssertGreaterThan(deltaAlt + deltaAz, 0.01)
    }
}
