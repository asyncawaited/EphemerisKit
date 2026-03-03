import Foundation

/// 地理坐标（角度制）
public struct GeoCoordinate: Sendable, Hashable {
    public let latitude: Double
    public let longitude: Double
    public let altitudeMeters: Double

    public init(latitude: Double, longitude: Double, altitudeMeters: Double = 0) {
        precondition((-90.0...90.0).contains(latitude), "Latitude must be in [-90, 90].")
        precondition((-180.0...180.0).contains(longitude), "Longitude must be in [-180, 180].")
        precondition(altitudeMeters.isFinite, "Altitude must be finite.")
        self.latitude = latitude
        self.longitude = longitude
        self.altitudeMeters = altitudeMeters
    }

    public init?(validatedLatitude latitude: Double, longitude: Double, altitudeMeters: Double = 0) {
        guard latitude.isFinite, longitude.isFinite, altitudeMeters.isFinite else { return nil }
        guard (-90.0...90.0).contains(latitude), (-180.0...180.0).contains(longitude) else { return nil }
        self.latitude = latitude
        self.longitude = longitude
        self.altitudeMeters = altitudeMeters
    }
}

/// 地平坐标（高度角 + 方位角）
public struct HorizontalCoordinates: Sendable, Hashable {
    public let altitude: Double
    public let azimuth: Double

    public init(altitude: Double, azimuth: Double) {
        self.altitude = altitude
        self.azimuth = azimuth
    }
}

/// 日类型分类
public enum DayType: String, Sendable, Hashable, CaseIterable, Codable {
    case normal
    case polarDay
    case polarNight
    case riseOnly
    case setOnly
}

/// 一天内的升落事件
public enum RiseSetEvents: Sendable, Hashable {
    case normal(rise: Date, set: Date, transit: Date?)
    case riseOnly(Date, transit: Date?)
    case setOnly(Date, transit: Date?)
    case polarDay(transit: Date?)
    case polarNight(transit: Date?)

    public var dayType: DayType {
        switch self {
        case .normal: return .normal
        case .riseOnly: return .riseOnly
        case .setOnly: return .setOnly
        case .polarDay: return .polarDay
        case .polarNight: return .polarNight
        }
    }

    public var rise: Date? {
        switch self {
        case let .normal(rise, _, _): return rise
        case let .riseOnly(rise, _): return rise
        case .setOnly, .polarDay, .polarNight: return nil
        }
    }

    public var `set`: Date? {
        switch self {
        case let .normal(_, set, _): return set
        case let .setOnly(set, _): return set
        case .riseOnly, .polarDay, .polarNight: return nil
        }
    }

    public var transit: Date? {
        switch self {
        case let .normal(_, _, t): return t
        case let .riseOnly(_, t): return t
        case let .setOnly(_, t): return t
        case let .polarDay(t): return t
        case let .polarNight(t): return t
        }
    }

    // 兼容旧太阳命名
    public var sunrise: Date? { rise }
    public var sunset: Date? { self.set }
    public var solarNoon: Date? { transit }
}

/// 事件阈值定义（天顶距）
public enum RiseSetDefinition: Sendable, Hashable {
    case officialSunriseSunset
    case geometricHorizon
    case customZenith(zenithDegrees: Double)
    case customAltitudeThreshold(altitudeDegrees: Double)

    public var zenithDegrees: Double {
        switch self {
        case .officialSunriseSunset: return 90.8333
        case .geometricHorizon: return 90.0
        case let .customZenith(zenithDegrees): return zenithDegrees
        case let .customAltitudeThreshold(altitudeDegrees): return 90.0 - altitudeDegrees
        }
    }

    public var altitudeThresholdDegrees: Double {
        switch self {
        case let .customAltitudeThreshold(altitudeDegrees):
            return altitudeDegrees
        default:
            return 90.0 - zenithDegrees
        }
    }
}

public enum CompassResolution: Sendable, Hashable, Codable {
    case four
    case eight
}

public enum CompassDirection: String, Sendable, Hashable, CaseIterable, Codable {
    case north
    case northEast
    case east
    case southEast
    case south
    case southWest
    case west
    case northWest

    public var zhName: String {
        switch self {
        case .north: return "北"
        case .northEast: return "东北"
        case .east: return "东"
        case .southEast: return "东南"
        case .south: return "南"
        case .southWest: return "西南"
        case .west: return "西"
        case .northWest: return "西北"
        }
    }

    public var shortName: String {
        switch self {
        case .north: return "N"
        case .northEast: return "NE"
        case .east: return "E"
        case .southEast: return "SE"
        case .south: return "S"
        case .southWest: return "SW"
        case .west: return "W"
        case .northWest: return "NW"
        }
    }
}

public enum Compass {
    public static func direction(fromAzimuth azimuth: Double, resolution: CompassResolution = .eight) -> CompassDirection {
        guard azimuth.isFinite else { return .north }
        let normalized = AngleUtil.wrap360(azimuth)
        switch resolution {
        case .four:
            let idx = Int(((normalized + 45.0) / 90.0).rounded(.down)) % 4
            switch idx {
            case 0: return .north
            case 1: return .east
            case 2: return .south
            default: return .west
            }
        case .eight:
            let idx = Int(((normalized + 22.5) / 45.0).rounded(.down)) % 8
            switch idx {
            case 0: return .north
            case 1: return .northEast
            case 2: return .east
            case 3: return .southEast
            case 4: return .south
            case 5: return .southWest
            case 6: return .west
            default: return .northWest
            }
        }
    }
}
