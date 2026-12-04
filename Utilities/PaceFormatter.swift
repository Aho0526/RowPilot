import Foundation

/// 500mペースの算出および表示範囲ガードを担う共通フォーマッタ
enum PaceFormatter {
    /// km/h 単位の速度から 500m ペース文字列を生成する
    static func formatPace(fromSpeedKmPerHour kmh: Double, fallback: String = "--:--") -> String {
        guard kmh.isFinite, kmh > 0 else { return fallback }
        let speedMps = kmh / LocationConstants.metersPerSecondToKmPerHour
        guard speedMps >= LocationConstants.minDisplaySpeedMps,
              speedMps <= LocationConstants.maxDisplaySpeedMps else {
            return fallback
        }
        let seconds = LocationConstants.paceReferenceDistance / speedMps
        return formatPace(seconds: seconds, fallback: fallback)
    }

    /// 秒単位の 500m ペースを検証し M:SS 形式へ変換する
    static func formatPace(seconds: TimeInterval, fallback: String = "--:--") -> String {
        guard seconds.isFinite,
              seconds >= LocationConstants.minValidPaceSeconds,
              seconds <= LocationConstants.maxValidPaceSeconds else {
            return fallback
        }
        let totalSeconds = Int(seconds)
        let minutes = totalSeconds / 60
        let remainingSeconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }

    /// 経過時間と積算距離から平均 500m ペース文字列を生成する
    static func formatAveragePace(
        elapsedTime: TimeInterval,
        distanceMeters: Double,
        fallback: String = "--:--"
    ) -> String {
        guard elapsedTime.isFinite,
              elapsedTime > 0,
              distanceMeters.isFinite,
              distanceMeters >= LocationConstants.minDistanceForAveragePaceMeters else {
            return fallback
        }
        let paceSeconds = (elapsedTime / distanceMeters) * LocationConstants.paceReferenceDistance
        return formatPace(seconds: paceSeconds, fallback: fallback)
    }
}
