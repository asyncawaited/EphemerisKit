import Foundation

public enum AngleUtil {
    public static func wrap360(_ value: Double) -> Double {
        var out = value.truncatingRemainder(dividingBy: 360.0)
        if out < 0 { out += 360.0 }
        return out
    }

    public static func wrap1440(_ value: Double) -> Double {
        var out = value.truncatingRemainder(dividingBy: 1440.0)
        if out < 0 { out += 1440.0 }
        return out
    }
}

@inline(__always) public func deg2rad(_ value: Double) -> Double { value * .pi / 180.0 }
@inline(__always) public func rad2deg(_ value: Double) -> Double { value * 180.0 / .pi }
@inline(__always) public func sinDeg(_ value: Double) -> Double { sin(deg2rad(value)) }
@inline(__always) public func cosDeg(_ value: Double) -> Double { cos(deg2rad(value)) }
@inline(__always) public func tanDeg(_ value: Double) -> Double { tan(deg2rad(value)) }
@inline(__always) public func clamp(_ value: Double, min lo: Double, max hi: Double) -> Double { Swift.max(lo, Swift.min(hi, value)) }

public enum TimeUtil {
    public static let earthRadiusMeters = 6_378_140.0

    public static func julianDay(for date: Date) -> Double {
        date.timeIntervalSince1970 / 86400.0 + 2440587.5
    }

    public static func utcSecondsOfDay(for date: Date) -> Double {
        let total = date.timeIntervalSince1970
        let day = floor(total / 86400.0)
        return total - day * 86400.0
    }

    /// Geometric dip of the apparent horizon caused by observer altitude.
    /// Returns degrees in [0, +inf), typically very small.
    public static func horizonDipDegrees(forAltitudeMeters altitudeMeters: Double) -> Double {
        let h = max(0, altitudeMeters)
        let ratio = clamp(earthRadiusMeters / (earthRadiusMeters + h), min: -1, max: 1)
        return rad2deg(acos(ratio))
    }
}

public struct EventSolver {
    public struct Config {
        var threshold: Double
        var epsilon: Double
        var coarseStepSeconds: TimeInterval
        var rootToleranceSeconds: Double

        public init(
            threshold: Double,
            epsilon: Double,
            coarseStepSeconds: TimeInterval,
            rootToleranceSeconds: Double
        ) {
            self.threshold = threshold
            self.epsilon = epsilon
            self.coarseStepSeconds = coarseStepSeconds
            self.rootToleranceSeconds = rootToleranceSeconds
        }
    }

    public static func solve(
        startOfDay: Date,
        nextDay: Date,
        config: Config,
        altitudeAt: (Date) -> Double
    ) -> RiseSetEvents {
        let sampleCount = Int(((nextDay.timeIntervalSince(startOfDay)) / config.coarseStepSeconds).rounded(.up))
        var samples: [(t: Date, f: Double)] = []
        samples.reserveCapacity(sampleCount + 1)

        for i in 0...sampleCount {
            let t = startOfDay.addingTimeInterval(Double(i) * config.coarseStepSeconds)
            if t > nextDay { break }
            samples.append((t, altitudeAt(t) - config.threshold))
        }
        if samples.last?.t != nextDay {
            samples.append((nextDay, altitudeAt(nextDay) - config.threshold))
        }

        var roots: [Date] = []
        var kinds: [DayType] = []

        for i in 0..<(samples.count - 1) {
            let a = samples[i]
            let b = samples[i + 1]
            if abs(a.f) <= config.epsilon {
                appendDedup(time: a.t, roots: &roots, kinds: &kinds, kind: slopeKind(index: i, samples: samples))
                continue
            }
            if (a.f < 0 && b.f > 0) || (a.f > 0 && b.f < 0) {
                let root = bisect(
                    start: a.t,
                    end: b.t,
                    toleranceSeconds: config.rootToleranceSeconds,
                    f: { altitudeAt($0) - config.threshold }
                )
                let kind: DayType = (a.f < b.f) ? .riseOnly : .setOnly
                appendDedup(time: root, roots: &roots, kinds: &kinds, kind: kind)
            }
        }

        let transit = estimateTransit(start: startOfDay, end: nextDay, altitudeAt: altitudeAt)
        let rise = firstEvent(kind: .riseOnly, roots: roots, kinds: kinds)
        let set = firstEvent(kind: .setOnly, roots: roots, kinds: kinds)

        if let rise, let set {
            return .normal(rise: rise, set: set, transit: transit)
        }
        if let rise {
            return .riseOnly(rise, transit: transit)
        }
        if let set {
            return .setOnly(set, transit: transit)
        }

        let noonAltitude = transit.map(altitudeAt) ?? altitudeAt(startOfDay.addingTimeInterval(12 * 3600))
        if noonAltitude > config.epsilon { return .polarDay(transit: transit) }
        if noonAltitude < -config.epsilon { return .polarNight(transit: transit) }
        return noonAltitude >= 0 ? .polarDay(transit: transit) : .polarNight(transit: transit)
    }

    private static func estimateTransit(start: Date, end: Date, altitudeAt: (Date) -> Double) -> Date? {
        let step: TimeInterval = 600
        var t = start
        var best = start
        var bestAlt = -Double.infinity
        while t <= end {
            let alt = altitudeAt(t)
            if alt > bestAlt {
                bestAlt = alt
                best = t
            }
            t = t.addingTimeInterval(step)
        }

        var left = max(start, best.addingTimeInterval(-step))
        var right = min(end, best.addingTimeInterval(step))
        for _ in 0..<25 {
            let d = right.timeIntervalSince(left)
            let m1 = left.addingTimeInterval(d / 3.0)
            let m2 = right.addingTimeInterval(-d / 3.0)
            if altitudeAt(m1) < altitudeAt(m2) {
                left = m1
            } else {
                right = m2
            }
        }
        return left.addingTimeInterval(right.timeIntervalSince(left) / 2.0)
    }

    private static func bisect(start: Date, end: Date, toleranceSeconds: Double, f: (Date) -> Double) -> Date {
        var lo = start
        var hi = end
        var flo = f(lo)
        while hi.timeIntervalSince(lo) > toleranceSeconds {
            let mid = lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2.0)
            let fm = f(mid)
            if (flo <= 0 && fm <= 0) || (flo >= 0 && fm >= 0) {
                lo = mid
                flo = fm
            } else {
                hi = mid
            }
        }
        return lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2.0)
    }

    private static func slopeKind(index: Int, samples: [(t: Date, f: Double)]) -> DayType {
        let i0 = max(0, index - 1)
        let i1 = min(samples.count - 1, index + 1)
        return samples[i1].f - samples[i0].f >= 0 ? .riseOnly : .setOnly
    }

    private static func appendDedup(time: Date, roots: inout [Date], kinds: inout [DayType], kind: DayType) {
        if let last = roots.last, abs(last.timeIntervalSince(time)) <= 120 { return }
        roots.append(time)
        kinds.append(kind)
    }

    private static func firstEvent(kind: DayType, roots: [Date], kinds: [DayType]) -> Date? {
        for (i, k) in kinds.enumerated() where k == kind { return roots[i] }
        return nil
    }
}
