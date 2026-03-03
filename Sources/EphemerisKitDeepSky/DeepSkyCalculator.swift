import Foundation
import EphemerisKitCore

/// J2000 赤道坐标（RA/Dec）
public struct EquatorialCoordinate: Sendable, Hashable {
    /// 赤经，单位小时，建议范围 [0, 24)
    public let rightAscensionHours: Double
    /// 赤纬，单位度，范围 [-90, 90]
    public let declinationDegrees: Double

    public init(rightAscensionHours: Double, declinationDegrees: Double) {
        self.rightAscensionHours = rightAscensionHours
        self.declinationDegrees = clamp(declinationDegrees, min: -90, max: 90)
    }
}

public struct DeepSkyPosition: Sendable, Hashable {
    public let horizontal: HorizontalCoordinates
    public let hourAngle: Double
    public let localSiderealTime: Double

    public init(horizontal: HorizontalCoordinates, hourAngle: Double, localSiderealTime: Double) {
        self.horizontal = horizontal
        self.hourAngle = hourAngle
        self.localSiderealTime = localSiderealTime
    }
}

/// 深空星体模块：基于输入 RA/Dec 计算地平坐标与升落事件
public struct DeepSkyCalculator: Sendable {
    public struct Configuration: Sendable, Hashable {
        public var eventDefinition: RiseSetDefinition
        public var rootToleranceSeconds: Double
        public var horizonEpsilonDegrees: Double
        public var coarseStepSeconds: TimeInterval

        public init(
            eventDefinition: RiseSetDefinition = .geometricHorizon,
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

    public func position(at date: Date, coordinate: GeoCoordinate, equatorial: EquatorialCoordinate) -> DeepSkyPosition {
        let jd = TimeUtil.julianDay(for: date)
        let t = (jd - 2451545.0) / 36525.0
        let gmst = AngleUtil.wrap360(
            280.46061837
                + 360.98564736629 * (jd - 2451545.0)
                + 0.000387933 * t * t
                - t * t * t / 38710000.0
        )
        let lst = AngleUtil.wrap360(gmst + coordinate.longitude)
        let raDeg = AngleUtil.wrap360(equatorial.rightAscensionHours * 15.0)
        var ha = lst - raDeg
        if ha > 180 { ha -= 360 }
        if ha < -180 { ha += 360 }

        let dec = equatorial.declinationDegrees
        let lat = coordinate.latitude
        let cosZenith = clamp(
            sinDeg(lat) * sinDeg(dec) + cosDeg(lat) * cosDeg(dec) * cosDeg(ha),
            min: -1,
            max: 1
        )
        let zenith = rad2deg(acos(cosZenith))
        let altitude = 90.0 - zenith

        let azimuthDenom = cosDeg(lat) * sinDeg(zenith)
        let azimuth: Double
        if abs(azimuthDenom) < 1e-12 {
            azimuth = ha > 0 ? 270 : 90
        } else {
            let base = clamp(
                (sinDeg(lat) * cosDeg(zenith) - sinDeg(dec)) / azimuthDenom,
                min: -1,
                max: 1
            )
            let acosBase = rad2deg(acos(base))
            azimuth = ha > 0 ? AngleUtil.wrap360(acosBase + 180.0) : AngleUtil.wrap360(540.0 - acosBase)
        }

        return DeepSkyPosition(
            horizontal: .init(altitude: altitude, azimuth: azimuth),
            hourAngle: ha,
            localSiderealTime: lst
        )
    }

    public func altitude(at date: Date, coordinate: GeoCoordinate, equatorial: EquatorialCoordinate) -> Double {
        position(at: date, coordinate: coordinate, equatorial: equatorial).horizontal.altitude
    }

    public func azimuth(at date: Date, coordinate: GeoCoordinate, equatorial: EquatorialCoordinate) -> Double {
        position(at: date, coordinate: coordinate, equatorial: equatorial).horizontal.azimuth
    }

    public func direction(at date: Date, coordinate: GeoCoordinate, equatorial: EquatorialCoordinate, resolution: CompassResolution = .eight) -> CompassDirection {
        Compass.direction(fromAzimuth: azimuth(at: date, coordinate: coordinate, equatorial: equatorial), resolution: resolution)
    }

    public func events(
        onLocalDayOf date: Date,
        coordinate: GeoCoordinate,
        equatorial: EquatorialCoordinate,
        in timeZone: TimeZone
    ) -> RiseSetEvents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfDay = calendar.startOfDay(for: date)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return .polarNight(transit: nil)
        }

        return EventSolver.solve(
            startOfDay: startOfDay,
            nextDay: nextDay,
            config: .init(
                threshold: configuration.eventDefinition.altitudeThresholdDegrees,
                epsilon: configuration.horizonEpsilonDegrees,
                coarseStepSeconds: configuration.coarseStepSeconds,
                rootToleranceSeconds: configuration.rootToleranceSeconds
            ),
            altitudeAt: { position(at: $0, coordinate: coordinate, equatorial: equatorial).horizontal.altitude }
        )
    }
}
