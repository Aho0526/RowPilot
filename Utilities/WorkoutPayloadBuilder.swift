import Foundation

enum WorkoutPayloadBuilder {
    static let maxSeriesPoints = 80
    static let maxRoutePoints = 100
    static let maxSplitRows = 24

    // MARK: - Time-Series Downsampling

    static func downsampleSeries(_ points: [WorkoutDataPoint], maxPoints: Int = maxSeriesPoints) -> [TeamWorkoutSeriesPoint] {
        guard !points.isEmpty, maxPoints >= 2 else { return [] }
        let sorted = points.sorted { $0.timeOffset < $1.timeOffset }
        let sampledIndices: [Int]
        if sorted.count <= maxPoints {
            sampledIndices = Array(sorted.indices)
        } else {
            var indices: [Int] = [0]
            let innerTarget = maxPoints - 2
            let step = Double(sorted.count - 2) / Double(innerTarget)
            var lastIdx = 0
            for i in 0..<innerTarget {
                let candidate = min(sorted.count - 2, max(lastIdx + 1, Int((Double(i) * step).rounded()) + 1))
                if candidate > lastIdx && candidate < sorted.count - 1 {
                    indices.append(candidate)
                    lastIdx = candidate
                }
            }
            if indices.last != sorted.count - 1 {
                indices.append(sorted.count - 1)
            }
            sampledIndices = indices
        }

        return sampledIndices.map { idx in
            let pt = sorted[idx]
            let validPace: Double? = (pt.pace.isFinite && pt.pace > 0 && pt.pace < 1200) ? round1(pt.pace) : nil
            let validDist: Double? = pt.distance.flatMap { $0.isFinite && $0 >= 0 ? round1($0) : nil }
            let validHR: Int? = pt.heartRate.flatMap { (1..<255).contains($0) ? $0 : nil }
            return TeamWorkoutSeriesPoint(
                t: round1(max(0, pt.timeOffset)),
                d: validDist,
                p: validPace,
                s: pt.spm > 0 ? pt.spm : nil,
                w: pt.power > 0 ? pt.power : nil,
                hr: validHR
            )
        }
    }

    // MARK: - Route Downsampling (Preserving GPS Gap Flags)

    static func downsampleRoute(_ points: [LocationData], maxPoints: Int = maxRoutePoints) -> [TeamRoutePoint] {
        guard !points.isEmpty, maxPoints >= 2 else { return [] }
        let indicesToKeep: [Int]
        if points.count <= maxPoints {
            indicesToKeep = Array(points.indices)
        } else {
            var required = Set<Int>([0, points.count - 1])
            for idx in points.indices where points[idx].isPostGap == true {
                required.insert(idx)
                if idx > 0 {
                    required.insert(idx - 1)
                }
            }

            if required.count >= maxPoints {
                // 必須点が多い場合は均等間引きしつつ始点終点は維持
                var picked = [0]
                let step = Double(points.count - 1) / Double(maxPoints - 1)
                for i in 1..<(maxPoints - 1) {
                    picked.append(Int((Double(i) * step).rounded()))
                }
                picked.append(points.count - 1)
                indicesToKeep = Array(Set(picked)).sorted()
            } else {
                var selected = required
                let remainingSlots = maxPoints - selected.count
                let step = Double(points.count - 1) / Double(remainingSlots + 1)
                for i in 1...remainingSlots {
                    let candidate = min(points.count - 1, max(0, Int((Double(i) * step).rounded())))
                    selected.insert(candidate)
                }
                indicesToKeep = selected.sorted()
            }
        }

        return indicesToKeep.map { idx in
            let p = points[idx]
            return TeamRoutePoint(
                lat: round5(p.latitude),
                lon: round5(p.longitude),
                gap: p.isPostGap == true ? true : nil
            )
        }
    }

    // MARK: - Split Derivation

    static func deriveSplits(from record: RowingRecord) -> [TeamWorkoutSplitItem] {
        if let existing = record.splits, !existing.isEmpty {
            return Array(existing.prefix(maxSplitRows))
        }
        guard let points = record.dataPoints, points.count >= 2 else {
            return []
        }

        let sorted = points.sorted { $0.timeOffset < $1.timeOffset }
        let distPoints = sorted.compactMap { pt -> (t: Double, d: Double, pt: WorkoutDataPoint)? in
            guard let d = pt.distance, d.isFinite, d >= 0 else { return nil }
            return (pt.timeOffset, d, pt)
        }

        if let maxDist = distPoints.map(\.d).max(), maxDist >= 450 {
            let chunkSize: Double
            if maxDist <= 12000 {
                chunkSize = 500
            } else if maxDist <= 24000 {
                chunkSize = 1000
            } else {
                chunkSize = ceil(maxDist / Double(maxSplitRows) / 500.0) * 500.0
            }
            return buildDistanceSplits(points: sorted, chunkSize: chunkSize, totalDistance: record.distance, totalDuration: record.duration)
        }

        if record.duration >= 120 {
            let count = min(maxSplitRows, max(2, Int(floor(record.duration / 120.0))))
            let intervalSec = record.duration / Double(count)
            return buildTimeSplits(points: sorted, intervalSec: intervalSec, segmentCount: count)
        }

        return []
    }

    private static func buildDistanceSplits(
        points: [WorkoutDataPoint],
        chunkSize: Double,
        totalDistance: Double,
        totalDuration: TimeInterval
    ) -> [TeamWorkoutSplitItem] {
        var splits: [TeamWorkoutSplitItem] = []
        let targetTotalDist = max(totalDistance, points.compactMap(\.distance).max() ?? 0)
        guard targetTotalDist > 10 else { return [] }

        var prevTime = 0.0
        var prevDist = 0.0
        var splitIndex = 1
        var nextBoundary = chunkSize

        while prevDist < targetTotalDist - 1.0 && splitIndex <= maxSplitRows {
            let boundary = min(targetTotalDist, nextBoundary)
            let boundaryTime = interpolatedTime(forDistance: boundary, in: points, fallbackTotalDist: targetTotalDist, fallbackTotalTime: totalDuration)
            let segDist = max(0, boundary - prevDist)
            let segTime = max(0, boundaryTime - prevTime)
            guard segDist >= 10 || segTime >= 2 else { break }

            let slice = points.filter { $0.timeOffset >= prevTime && $0.timeOffset <= boundaryTime }
            let pace = (segDist > 0 && segTime > 0) ? (segTime / segDist) * 500.0 : 0
            let spms = slice.map(\.spm).filter { $0 > 0 }
            let watts = slice.map(\.power).filter { $0 > 0 }
            let hrs = slice.compactMap(\.heartRate).filter { (1..<255).contains($0) }

            splits.append(
                TeamWorkoutSplitItem(
                    index: splitIndex,
                    label: "\(Int(boundary.rounded()))m",
                    distanceM: round1(segDist),
                    durationSec: round1(segTime),
                    paceSec: round1(pace),
                    spm: spms.isEmpty ? nil : Int(round(Double(spms.reduce(0, +)) / Double(spms.count))),
                    watt: watts.isEmpty ? nil : Int(round(Double(watts.reduce(0, +)) / Double(watts.count))),
                    heartRate: hrs.isEmpty ? nil : Int(round(Double(hrs.reduce(0, +)) / Double(hrs.count))),
                    isRest: false
                )
            )
            prevDist = boundary
            prevTime = boundaryTime
            nextBoundary += chunkSize
            splitIndex += 1
        }
        return splits
    }

    private static func buildTimeSplits(
        points: [WorkoutDataPoint],
        intervalSec: TimeInterval,
        segmentCount: Int
    ) -> [TeamWorkoutSplitItem] {
        var splits: [TeamWorkoutSplitItem] = []
        for idx in 1...segmentCount {
            let startT = Double(idx - 1) * intervalSec
            let endT = Double(idx) * intervalSec
            let slice = points.filter { $0.timeOffset >= startT && $0.timeOffset <= endT }
            let distVals = slice.compactMap(\.distance).filter { $0.isFinite && $0 >= 0 }
            let segDist = (distVals.max() ?? 0) - (distVals.min() ?? 0)
            let validPaces = slice.map(\.pace).filter { $0.isFinite && $0 > 0 && $0 < 1200 }
            let pace: Double
            if segDist > 10 && intervalSec > 0 {
                pace = (intervalSec / segDist) * 500.0
            } else if !validPaces.isEmpty {
                pace = validPaces.reduce(0, +) / Double(validPaces.count)
            } else {
                pace = 0
            }
            let spms = slice.map(\.spm).filter { $0 > 0 }
            let watts = slice.map(\.power).filter { $0 > 0 }
            let hrs = slice.compactMap(\.heartRate).filter { (1..<255).contains($0) }

            splits.append(
                TeamWorkoutSplitItem(
                    index: idx,
                    label: "\(idx * Int((intervalSec / 60.0).rounded()))min",
                    distanceM: round1(max(0, segDist)),
                    durationSec: round1(intervalSec),
                    paceSec: round1(pace),
                    spm: spms.isEmpty ? nil : Int(round(Double(spms.reduce(0, +)) / Double(spms.count))),
                    watt: watts.isEmpty ? nil : Int(round(Double(watts.reduce(0, +)) / Double(watts.count))),
                    heartRate: hrs.isEmpty ? nil : Int(round(Double(hrs.reduce(0, +)) / Double(hrs.count))),
                    isRest: false
                )
            )
        }
        return splits
    }

    private static func interpolatedTime(
        forDistance targetDist: Double,
        in points: [WorkoutDataPoint],
        fallbackTotalDist: Double,
        fallbackTotalTime: TimeInterval
    ) -> TimeInterval {
        let distPoints = points.filter { ($0.distance ?? -1) >= 0 }
        guard !distPoints.isEmpty else {
            guard fallbackTotalDist > 0 else { return fallbackTotalTime }
            return fallbackTotalTime * min(1.0, max(0.0, targetDist / fallbackTotalDist))
        }
        if let first = distPoints.first, targetDist <= (first.distance ?? 0) {
            return first.timeOffset
        }
        for i in 1..<distPoints.count {
            let p0 = distPoints[i - 1]
            let p1 = distPoints[i]
            let d0 = p0.distance ?? 0
            let d1 = p1.distance ?? 0
            if d1 >= targetDist && d1 > d0 {
                let ratio = (targetDist - d0) / (d1 - d0)
                return p0.timeOffset + (p1.timeOffset - p0.timeOffset) * ratio
            }
        }
        if let last = distPoints.last, let lastD = last.distance, lastD > 0, targetDist > lastD, fallbackTotalTime > last.timeOffset, fallbackTotalDist > lastD {
            let ratio = (targetDist - lastD) / (fallbackTotalDist - lastD)
            return last.timeOffset + (fallbackTotalTime - last.timeOffset) * ratio
        }
        return fallbackTotalTime
    }

    // MARK: - Queue Compaction

    static func compactRecordForQueue(_ record: RowingRecord) -> RowingRecord {
        var compact = record
        let derivedSplits = deriveSplits(from: record)
        if !derivedSplits.isEmpty {
            compact.splits = derivedSplits
        }
        if let dp = record.dataPoints, !dp.isEmpty {
            let downsampled = downsampleSeries(dp, maxPoints: maxSeriesPoints)
            compact.dataPoints = downsampled.map {
                WorkoutDataPoint(
                    timeOffset: $0.t,
                    pace: $0.p ?? 0,
                    spm: $0.s ?? 0,
                    power: $0.w ?? 0,
                    distance: $0.d,
                    heartRate: $0.hr
                )
            }
        } else {
            compact.dataPoints = nil
        }

        if let rp = record.routePoints, !rp.isEmpty {
            let downsampledRoute = downsampleRoute(rp, maxPoints: maxRoutePoints)
            compact.routePoints = downsampledRoute.map {
                LocationData(latitude: $0.lat, longitude: $0.lon, isPostGap: $0.gap)
            }
        } else {
            compact.routePoints = nil
        }
        return compact
    }

    private static func round1(_ value: Double) -> Double {
        (value * 10.0).rounded() / 10.0
    }

    private static func round5(_ value: Double) -> Double {
        (value * 100000.0).rounded() / 100000.0
    }
}
