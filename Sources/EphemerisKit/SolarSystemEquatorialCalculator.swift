import Foundation
import EphemerisKitDeepSky

/// Geocentric solar-system targets supported by ``SolarSystemEquatorialCalculator``.
///
/// Design note:
/// - `.sun` is handled by `SolarCalculator`.
/// - `.earth` is not an observable target in geocentric RA/Dec.
public enum SolarSystemBody: UInt, Sendable, CaseIterable {
    case mercury = 1
    case venus = 2
    case mars = 3
    case jupiter = 4
    case saturn = 5
    case uranus = 6
    case neptune = 7
    case earthsMoon = 8
}

/// Approximate geocentric equatorial coordinates (RA/Dec) for major solar-system bodies.
///
/// Accuracy is suitable for UI display, rise/set estimates, and non-precision pointing.
/// It is not intended for high-precision astrometry or scientific reduction pipelines.
public struct SolarSystemEquatorialCalculator: Sendable {
    public init() {}

    public func equatorialCoordinate(for body: SolarSystemBody, at date: Date) -> EquatorialCoordinate {
        switch body {
        case .earthsMoon:
            return moonEquatorial(at: date)
        case .mercury:
            return planetEquatorial(.mercury, at: date)
        case .venus:
            return planetEquatorial(.venus, at: date)
        case .mars:
            return planetEquatorial(.mars, at: date)
        case .jupiter:
            return planetEquatorial(.jupiter, at: date)
        case .saturn:
            return planetEquatorial(.saturn, at: date)
        case .uranus:
            return planetEquatorial(.uranus, at: date)
        case .neptune:
            return planetEquatorial(.neptune, at: date)
        }
    }
}

private extension SolarSystemEquatorialCalculator {
    enum Planet {
        case mercury, venus, mars, jupiter, saturn, uranus, neptune, earth
    }

    struct OrbitalElements {
        let N: Double
        let i: Double
        let w: Double
        let a: Double
        let e: Double
        let M: Double
    }

    func planetEquatorial(_ planet: Planet, at date: Date) -> EquatorialCoordinate {
        let d = daysSinceJ2000(date)
        let p = elements(planet, d)
        let ePlanet = eccentricAnomaly(M: p.M, e: p.e)

        let xv = p.a * (cos(ePlanet) - p.e)
        let yv = p.a * (sqrt(1.0 - p.e * p.e) * sin(ePlanet))
        let v = atan2Deg(yv, xv)
        let r = sqrt(xv * xv + yv * yv)

        let xh = r * (cosDeg(p.N) * cosDeg(v + p.w) - sinDeg(p.N) * sinDeg(v + p.w) * cosDeg(p.i))
        let yh = r * (sinDeg(p.N) * cosDeg(v + p.w) + cosDeg(p.N) * sinDeg(v + p.w) * cosDeg(p.i))
        let zh = r * (sinDeg(v + p.w) * sinDeg(p.i))

        let e = elements(.earth, d)
        let eE = eccentricAnomaly(M: e.M, e: e.e)
        let xeV = e.a * (cos(eE) - e.e)
        let yeV = e.a * (sqrt(1.0 - e.e * e.e) * sin(eE))
        let ve = atan2Deg(yeV, xeV)
        let re = sqrt(xeV * xeV + yeV * yeV)
        let xe = re * cosDeg(ve + e.w)
        let ye = re * sinDeg(ve + e.w)

        let xg = xh - xe
        let yg = yh - ye
        let zg = zh

        return eclipticRectangularToEquatorial(x: xg, y: yg, z: zg, d: d)
    }

    func moonEquatorial(at date: Date) -> EquatorialCoordinate {
        let d = daysSinceJ2000(date)

        let N = normalize360(125.1228 - 0.0529538083 * d)
        let w = normalize360(318.0634 + 0.1643573223 * d)
        let a = 60.2666
        let e = 0.054900
        let M = normalize360(115.3654 + 13.0649929509 * d)

        let E0 = M + rad2deg(e * sinDeg(M) * (1.0 + e * cosDeg(M)))
        let E = deg2rad(E0)

        let xv = a * (cos(E) - e)
        let yv = a * (sqrt(1.0 - e * e) * sin(E))
        let v = atan2Deg(yv, xv)
        var r = sqrt(xv * xv + yv * yv)

        var lon = v + w
        let Ms = normalize360(356.0470 + 0.9856002585 * d)
        let ws = normalize360(282.9404 + 4.70935e-5 * d)
        let Ls = normalize360(Ms + ws)
        let Lm = normalize360(M + w + N)
        let D = normalize360(Lm - Ls)
        let F = normalize360(Lm - N)

        lon += -1.274 * sinDeg(M - 2.0 * D)
        lon += 0.658 * sinDeg(2.0 * D)
        lon += -0.186 * sinDeg(Ms)
        lon += -0.059 * sinDeg(2.0 * M - 2.0 * D)
        lon += -0.057 * sinDeg(M - 2.0 * D + Ms)
        lon += 0.053 * sinDeg(M + 2.0 * D)
        lon += 0.046 * sinDeg(2.0 * D - Ms)
        lon += 0.041 * sinDeg(M - Ms)
        lon += -0.035 * sinDeg(D)
        lon += -0.031 * sinDeg(M + Ms)
        lon += -0.015 * sinDeg(2.0 * F - 2.0 * D)
        lon += 0.011 * sinDeg(M - 4.0 * D)

        var latCorr = 0.0
        latCorr += -0.173 * sinDeg(F - 2.0 * D)
        latCorr += -0.055 * sinDeg(M - F - 2.0 * D)
        latCorr += -0.046 * sinDeg(M + F - 2.0 * D)
        latCorr += 0.033 * sinDeg(F + 2.0 * D)
        latCorr += 0.017 * sinDeg(2.0 * M + F)

        r += -0.58 * cosDeg(M - 2.0 * D)
        r += -0.46 * cosDeg(2.0 * D)

        let xh = r * cosDeg(lon) * cosDeg(latCorr)
        let yh = r * sinDeg(lon) * cosDeg(latCorr)
        let zh = r * sinDeg(latCorr)

        return eclipticRectangularToEquatorial(x: xh, y: yh, z: zh, d: d)
    }

    func eclipticRectangularToEquatorial(x: Double, y: Double, z: Double, d: Double) -> EquatorialCoordinate {
        let ecl = 23.4393 - 3.563e-7 * d
        let xe = x
        let ye = y * cosDeg(ecl) - z * sinDeg(ecl)
        let ze = y * sinDeg(ecl) + z * cosDeg(ecl)

        let raDeg = normalize360(atan2Deg(ye, xe))
        let decDeg = atan2Deg(ze, sqrt(xe * xe + ye * ye))
        return EquatorialCoordinate(rightAscensionHours: raDeg / 15.0, declinationDegrees: decDeg)
    }

    func elements(_ planet: Planet, _ d: Double) -> OrbitalElements {
        switch planet {
        case .mercury:
            return .init(
                N: normalize360(48.3313 + 3.24587e-5 * d),
                i: 7.0047 + 5.00e-8 * d,
                w: normalize360(29.1241 + 1.01444e-5 * d),
                a: 0.387098,
                e: 0.205635 + 5.59e-10 * d,
                M: normalize360(168.6562 + 4.0923344368 * d)
            )
        case .venus:
            return .init(
                N: normalize360(76.6799 + 2.46590e-5 * d),
                i: 3.3946 + 2.75e-8 * d,
                w: normalize360(54.8910 + 1.38374e-5 * d),
                a: 0.723330,
                e: 0.006773 - 1.302e-9 * d,
                M: normalize360(48.0052 + 1.6021302244 * d)
            )
        case .earth:
            return .init(
                N: 0,
                i: 0,
                w: normalize360(282.9404 + 4.70935e-5 * d),
                a: 1.000000,
                e: 0.016709 - 1.151e-9 * d,
                M: normalize360(356.0470 + 0.9856002585 * d)
            )
        case .mars:
            return .init(
                N: normalize360(49.5574 + 2.11081e-5 * d),
                i: 1.8497 - 1.78e-8 * d,
                w: normalize360(286.5016 + 2.92961e-5 * d),
                a: 1.523688,
                e: 0.093405 + 2.516e-9 * d,
                M: normalize360(18.6021 + 0.5240207766 * d)
            )
        case .jupiter:
            return .init(
                N: normalize360(100.4542 + 2.76854e-5 * d),
                i: 1.3030 - 1.557e-7 * d,
                w: normalize360(273.8777 + 1.64505e-5 * d),
                a: 5.20256,
                e: 0.048498 + 4.469e-9 * d,
                M: normalize360(19.8950 + 0.0830853001 * d)
            )
        case .saturn:
            return .init(
                N: normalize360(113.6634 + 2.38980e-5 * d),
                i: 2.4886 - 1.081e-7 * d,
                w: normalize360(339.3939 + 2.97661e-5 * d),
                a: 9.55475,
                e: 0.055546 - 9.499e-9 * d,
                M: normalize360(316.9670 + 0.0334442282 * d)
            )
        case .uranus:
            return .init(
                N: normalize360(74.0005 + 1.3978e-5 * d),
                i: 0.7733 + 1.9e-8 * d,
                w: normalize360(96.6612 + 3.0565e-5 * d),
                a: 19.18171 - 1.55e-8 * d,
                e: 0.047318 + 7.45e-9 * d,
                M: normalize360(142.5905 + 0.011725806 * d)
            )
        case .neptune:
            return .init(
                N: normalize360(131.7806 + 3.0173e-5 * d),
                i: 1.7700 - 2.55e-7 * d,
                w: normalize360(272.8461 - 6.027e-6 * d),
                a: 30.05826 + 3.313e-8 * d,
                e: 0.008606 + 2.15e-9 * d,
                M: normalize360(260.2471 + 0.005995147 * d)
            )
        }
    }

    func daysSinceJ2000(_ date: Date) -> Double {
        let jd = date.timeIntervalSince1970 / 86400.0 + 2440587.5
        return jd - 2451543.5
    }

    func eccentricAnomaly(M: Double, e: Double) -> Double {
        var E = deg2rad(M)
        for _ in 0..<8 {
            E = E - (E - e * sin(E) - deg2rad(M)) / (1 - e * cos(E))
        }
        return E
    }

    func normalize360(_ angle: Double) -> Double {
        var a = angle.truncatingRemainder(dividingBy: 360)
        if a < 0 { a += 360 }
        return a
    }

    func sinDeg(_ d: Double) -> Double { sin(deg2rad(d)) }
    func cosDeg(_ d: Double) -> Double { cos(deg2rad(d)) }
    func atan2Deg(_ y: Double, _ x: Double) -> Double { rad2deg(atan2(y, x)) }
    func deg2rad(_ d: Double) -> Double { d * .pi / 180.0 }
    func rad2deg(_ r: Double) -> Double { r * 180.0 / .pi }
}
