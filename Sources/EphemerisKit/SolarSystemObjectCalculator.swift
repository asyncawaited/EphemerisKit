import Foundation
import EphemerisKitCore
import EphemerisKitSolarSystem
import EphemerisKitDeepSky

/// 太阳系目标枚举（与旧 C++ 枚举值保持一致，便于迁移）
public enum SolarSystemObject: UInt, Sendable, CaseIterable {
    case earth = 0
    case mercury = 1
    case venus = 2
    case mars = 3
    case jupiter = 4
    case saturn = 5
    case uranus = 6
    case neptune = 7
    case earthsMoon = 8
    case sun = 9
}

/// 统一的太阳系位置结果（对齐“传枚举拿结果”的调用方式）
public struct SolarSystemObjectPosition: Sendable, Hashable {
    public let horizontal: HorizontalCoordinates
    public let equatorial: EquatorialCoordinate?
    public let zenith: Double?
    public let declination: Double?
    public let hourAngle: Double?
    public let equationOfTimeMinutes: Double?

    public init(
        horizontal: HorizontalCoordinates,
        equatorial: EquatorialCoordinate?,
        zenith: Double?,
        declination: Double?,
        hourAngle: Double?,
        equationOfTimeMinutes: Double?
    ) {
        self.horizontal = horizontal
        self.equatorial = equatorial
        self.zenith = zenith
        self.declination = declination
        self.hourAngle = hourAngle
        self.equationOfTimeMinutes = equationOfTimeMinutes
    }
}

/// 太阳系统一计算入口：
/// - 太阳：走 `SolarCalculator`
/// - 其他太阳系天体：走 `SolarSystemEquatorialCalculator -> DeepSkyCalculator`
public struct SolarSystemObjectCalculator: Sendable {
    public let solarCalculator: SolarCalculator
    public let deepSkyCalculator: DeepSkyCalculator
    public let equatorialCalculator: SolarSystemEquatorialCalculator

    public init(
        solarConfiguration: SolarCalculator.Configuration = .init(),
        deepSkyConfiguration: DeepSkyCalculator.Configuration = .init()
    ) {
        self.solarCalculator = SolarCalculator(configuration: solarConfiguration)
        self.deepSkyCalculator = DeepSkyCalculator(configuration: deepSkyConfiguration)
        self.equatorialCalculator = SolarSystemEquatorialCalculator()
    }

    /// 计算指定太阳系目标在某时刻、某地的地平坐标等信息。
    /// - Returns: `.earth` 返回 `nil`（地心坐标系下不作为观测目标）。
    public func position(of object: SolarSystemObject, at date: Date, coordinate: GeoCoordinate) -> SolarSystemObjectPosition? {
        switch object {
        case .sun:
            let p = solarCalculator.position(at: date, coordinate: coordinate)
            return .init(
                horizontal: p.horizontal,
                equatorial: nil,
                zenith: p.zenith,
                declination: p.declination,
                hourAngle: p.hourAngle,
                equationOfTimeMinutes: p.equationOfTimeMinutes
            )
        case .earth:
            return nil
        default:
            guard let body = mapToBody(object) else { return nil }
            let eq = equatorialCalculator.equatorialCoordinate(for: body, at: date)
            let p = deepSkyCalculator.position(at: date, coordinate: coordinate, equatorial: eq)
            return .init(
                horizontal: p.horizontal,
                equatorial: eq,
                zenith: nil,
                declination: eq.declinationDegrees,
                hourAngle: p.hourAngle,
                equationOfTimeMinutes: nil
            )
        }
    }

    public func altitude(of object: SolarSystemObject, at date: Date, coordinate: GeoCoordinate) -> Double? {
        position(of: object, at: date, coordinate: coordinate)?.horizontal.altitude
    }

    public func azimuth(of object: SolarSystemObject, at date: Date, coordinate: GeoCoordinate) -> Double? {
        position(of: object, at: date, coordinate: coordinate)?.horizontal.azimuth
    }

    public func direction(
        of object: SolarSystemObject,
        at date: Date,
        coordinate: GeoCoordinate,
        resolution: CompassResolution = .eight
    ) -> CompassDirection? {
        guard let az = azimuth(of: object, at: date, coordinate: coordinate) else { return nil }
        return Compass.direction(fromAzimuth: az, resolution: resolution)
    }

    /// 计算指定太阳系目标在“该时区本地日”的升落事件。
    /// - Parameters:
    ///   - date: 作为“本地日锚点”的 `Date`（会先按 `timeZone` 取 `startOfDay`）。
    ///   - timeZone: 业务层必须显式传入时区，避免隐式时区导致“当天”错位。
    /// - Returns: `.earth` 返回 `nil`（地心坐标系下不作为观测目标）。
    public func events(
        of object: SolarSystemObject,
        onLocalDayOf date: Date,
        coordinate: GeoCoordinate,
        in timeZone: TimeZone
    ) -> RiseSetEvents? {
        let dip = TimeUtil.horizonDipDegrees(forAltitudeMeters: coordinate.altitudeMeters)
        switch object {
        case .sun:
            return solarCalculator.events(onLocalDayOf: date, coordinate: coordinate, in: timeZone)
        case .earth:
            return nil
        case .earthsMoon:
            guard let body = mapToBody(object) else { return nil }
            let eq = equatorialCalculator.equatorialCoordinate(for: body, at: date)
            // Old C++ style for Moon events:
            // h0 = parallax - refraction - apparentRadius - horizonDip
            // approx parallax 57', apparent diameter 0.5181 deg.
            let threshold = (57.0 / 60.0) - (34.0 / 60.0) - (0.5181 / 2.0) - dip
            return deepSkyCalculator.events(
                onLocalDayOf: date,
                coordinate: coordinate,
                equatorial: eq,
                in: timeZone,
                altitudeThresholdOverride: threshold
            )
        default:
            guard let body = mapToBody(object) else { return nil }
            let eq = equatorialCalculator.equatorialCoordinate(for: body, at: date)
            // Old C++ style for non-solar/non-lunar targets:
            // h0 = -refraction - horizonDip
            let threshold = -(34.0 / 60.0) - dip
            return deepSkyCalculator.events(
                onLocalDayOf: date,
                coordinate: coordinate,
                equatorial: eq,
                in: timeZone,
                altitudeThresholdOverride: threshold
            )
        }
    }

    private func mapToBody(_ object: SolarSystemObject) -> SolarSystemBody? {
        switch object {
        case .mercury: return .mercury
        case .venus: return .venus
        case .mars: return .mars
        case .jupiter: return .jupiter
        case .saturn: return .saturn
        case .uranus: return .uranus
        case .neptune: return .neptune
        case .earthsMoon: return .earthsMoon
        case .earth, .sun: return nil
        }
    }
}
