import Foundation
import EphemerisKitCore

public struct SolarPosition: Sendable, Hashable {
    public let altitude: Double
    public let azimuth: Double
    public let zenith: Double
    public let declination: Double
    public let hourAngle: Double
    public let equationOfTimeMinutes: Double

    public init(
        altitude: Double,
        azimuth: Double,
        zenith: Double,
        declination: Double,
        hourAngle: Double,
        equationOfTimeMinutes: Double
    ) {
        self.altitude = altitude
        self.azimuth = azimuth
        self.zenith = zenith
        self.declination = declination
        self.hourAngle = hourAngle
        self.equationOfTimeMinutes = equationOfTimeMinutes
    }

    public var horizontal: HorizontalCoordinates {
        .init(altitude: altitude, azimuth: azimuth)
    }
}

/// 太阳系模块：当前提供太阳位置与升落事件
public struct SolarCalculator: Sendable {
    public struct Configuration: Sendable, Hashable {
        public var eventDefinition: RiseSetDefinition
        public var rootToleranceSeconds: Double
        public var horizonEpsilonDegrees: Double
        public var coarseStepSeconds: TimeInterval

        public init(
            eventDefinition: RiseSetDefinition = .officialSunriseSunset,
            rootToleranceSeconds: Double = 0.5,
            horizonEpsilonDegrees: Double = 0.02,
            coarseStepSeconds: TimeInterval = 300
        ) {
            self.eventDefinition = eventDefinition
            self.rootToleranceSeconds = max(0.01, rootToleranceSeconds)
            self.horizonEpsilonDegrees = max(0, horizonEpsilonDegrees)
            self.coarseStepSeconds = max(30, coarseStepSeconds)
        }
    }

    public let configuration: Configuration

    public init(configuration: Configuration = .init()) {
        self.configuration = configuration
    }

    public func position(at date: Date, coordinate: GeoCoordinate) -> SolarPosition {
        let jd = TimeUtil.julianDay(for: date)
        let t = (jd - 2451545.0) / 36525.0

        let l0 = AngleUtil.wrap360(280.46646 + t * (36000.76983 + t * 0.0003032))
        let m = 357.52911 + t * (35999.05029 - 0.0001537 * t)
        let e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)

        let c = sinDeg(m) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sinDeg(2 * m) * (0.019993 - 0.000101 * t)
            + sinDeg(3 * m) * 0.000289

        let trueLong = l0 + c
        let omega = 125.04 - 1934.136 * t
        let lambda = trueLong - 0.00569 - 0.00478 * sinDeg(omega)

        let epsilon0 = 23.0 + (26.0 + (21.448 - t * (46.815 + t * (0.00059 - 0.001813 * t))) / 60.0) / 60.0
        let epsilon = epsilon0 + 0.00256 * cosDeg(omega)

        let decl = rad2deg(asin(sinDeg(epsilon) * sinDeg(lambda)))

        let y = pow(tanDeg(epsilon / 2.0), 2)
        let eqTime = 4.0 * rad2deg(
            y * sinDeg(2 * l0)
                - 2 * e * sinDeg(m)
                + 4 * e * y * sinDeg(m) * cosDeg(2 * l0)
                - 0.5 * y * y * sinDeg(4 * l0)
                - 1.25 * e * e * sinDeg(2 * m)
        )

        let seconds = TimeUtil.utcSecondsOfDay(for: date)
        let trueSolarTimeMinutes = AngleUtil.wrap1440(seconds / 60.0 + eqTime + 4.0 * coordinate.longitude)
        let hourAngle = trueSolarTimeMinutes / 4.0 < 0
            ? trueSolarTimeMinutes / 4.0 + 180.0
            : trueSolarTimeMinutes / 4.0 - 180.0

        let cosZenith = clamp(
            sinDeg(coordinate.latitude) * sinDeg(decl)
                + cosDeg(coordinate.latitude) * cosDeg(decl) * cosDeg(hourAngle),
            min: -1,
            max: 1
        )
        let zenith = rad2deg(acos(cosZenith))
        let altitude = 90.0 - zenith

        let azimuthDenom = cosDeg(coordinate.latitude) * sinDeg(zenith)
        let azimuth: Double
        if abs(azimuthDenom) < 1e-12 {
            azimuth = hourAngle > 0 ? 270 : 90
        } else {
            let base = clamp(
                (sinDeg(coordinate.latitude) * cosDeg(zenith) - sinDeg(decl)) / azimuthDenom,
                min: -1,
                max: 1
            )
            let acosBase = rad2deg(acos(base))
            azimuth = hourAngle > 0 ? AngleUtil.wrap360(acosBase + 180.0) : AngleUtil.wrap360(540.0 - acosBase)
        }

        return SolarPosition(
            altitude: altitude,
            azimuth: azimuth,
            zenith: zenith,
            declination: decl,
            hourAngle: hourAngle,
            equationOfTimeMinutes: eqTime
        )
    }

    public func altitude(at date: Date, coordinate: GeoCoordinate) -> Double {
        position(at: date, coordinate: coordinate).altitude
    }

    public func azimuth(at date: Date, coordinate: GeoCoordinate) -> Double {
        position(at: date, coordinate: coordinate).azimuth
    }

    public func horizontalCoordinates(at date: Date, coordinate: GeoCoordinate) -> HorizontalCoordinates {
        position(at: date, coordinate: coordinate).horizontal
    }

    public func direction(fromAzimuth azimuth: Double, resolution: CompassResolution = .eight) -> CompassDirection {
        Compass.direction(fromAzimuth: azimuth, resolution: resolution)
    }

    public func direction(at date: Date, coordinate: GeoCoordinate, resolution: CompassResolution = .eight) -> CompassDirection {
        Compass.direction(fromAzimuth: azimuth(at: date, coordinate: coordinate), resolution: resolution)
    }

    public func events(onLocalDayOf date: Date, coordinate: GeoCoordinate, in timeZone: TimeZone) -> RiseSetEvents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfDay = calendar.startOfDay(for: date)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return .polarNight(transit: nil)
        }

        let dip = TimeUtil.horizonDipDegrees(forAltitudeMeters: coordinate.altitudeMeters)
        let threshold = configuration.eventDefinition.altitudeThresholdDegrees - dip
        return EventSolver.solve(
            startOfDay: startOfDay,
            nextDay: nextDay,
            config: .init(
                threshold: threshold,
                epsilon: configuration.horizonEpsilonDegrees,
                coarseStepSeconds: configuration.coarseStepSeconds,
                rootToleranceSeconds: configuration.rootToleranceSeconds
            ),
            altitudeAt: { position(at: $0, coordinate: coordinate).altitude }
        )
    }
}

// 兼容旧命名
public typealias SolarDayType = DayType
public typealias SolarEvents = RiseSetEvents
public typealias SolarEventDefinition = RiseSetDefinition
