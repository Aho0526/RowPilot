import Foundation

/// 速度フィルタへ渡す1回分の位置・速度サンプル
struct SpeedSample {
    let timestamp: Date
    let speedMps: Double
    let speedAccuracyMps: Double
    let horizontalAccuracy: Double
    let courseDegrees: Double
    let courseAccuracyDegrees: Double
    let coordinateDeltaDistance: Double?
    let coordinateDeltaTime: TimeInterval?
}

/// 速度フィルタの処理結果
struct PaceFilterOutput {
    let displaySpeedMps: Double
    let isTurning: Bool
    let didAcceptSample: Bool
}

/// GPS速度の検証・ジャイロ旋回検知・旋回復帰時の即時シードを行う純粋ロジックフィルタ
final class PaceSpeedFilter {
    // MARK: - Tuning Constants
    private let yawDeadzoneDegPerSec: Double = 3.0
    private let yawEnterTurnDegPerSec: Double = 15.0
    private let yawExitTurnDegPerSec: Double = 6.0
    private let yawEnterHoldSeconds: TimeInterval = 0.5
    private let yawExitHoldSeconds: TimeInterval = 1.2
    private let yawCumulativeWindowSeconds: TimeInterval = 4.0
    private let yawCumulativeThresholdDeg: Double = 45.0

    private let gpsCourseTurnRateThresholdDegPerSec: Double = 15.0
    private let gpsCourseLowSpeedCutoffMps: Double = 2.5
    private let gpsCourseStraightDiffLimitDeg: Double = 12.0
    private let gpsTurnExitHoldSeconds: TimeInterval = 1.2
    private let gpsCumulativeHeadingWindowSeconds: TimeInterval = 4.0
    private let gpsCumulativeHeadingThresholdDeg: Double = 60.0

    private let postTurnRecoveryTimeoutSeconds: TimeInterval = 3.0
    private let postTurnMaxCourseDiffDeg: Double = 20.0
    private let emaAlpha: Double = 0.4
    private let straightOverrideHoldSeconds: TimeInterval = 3.0
    private let straightOverrideMinSpeedMps: Double = 2.5

    // MARK: - Internal State
    private(set) var isTurning: Bool = false
    private var isGyroTurning: Bool = false
    private var isGpsTurning: Bool = false
    private var isGyroOverrideActive: Bool = false

    private var filteredYawRateDegPerSec: Double = 0.0
    private var lastYawTimestamp: Date?
    private var highYawSince: Date?
    private var lowYawSince: Date?
    private var yawDeltaHistory: [(timestamp: Date, signedDeltaDeg: Double)] = []

    private var lastValidCourseDegrees: Double?
    private var lastValidCourseTimestamp: Date?
    private var gpsHeadingHistory: [(timestamp: Date, signedDeltaDeg: Double)] = []
    private var gpsTurnLowRateSince: Date?
    private var gpsStraightSince: Date?

    private var smoothedSpeedMps: Double?
    private var lastAcceptedSpeedTimestamp: Date?
    private var awaitingPostTurnRecovery: Bool = false
    private var postTurnRecoveryStartedAt: Date?
    private var pendingJumpCandidate: (speedMps: Double, timestamp: Date)?

    // MARK: - Public API

    /// 鉛直軸ヨー角速度を入力し、最新の旋回判定状態を返す
    @discardableResult
    func updateYawRate(degPerSec: Double, at timestamp: Date) -> Bool {
        guard degPerSec.isFinite else { return isTurning }

        let dt: TimeInterval
        if let prev = lastYawTimestamp {
            let rawDt = timestamp.timeIntervalSince(prev)
            guard rawDt > 0 else { return isTurning }
            if rawDt > 1.0 {
                yawDeltaHistory.removeAll()
                filteredYawRateDegPerSec = 0.0
                highYawSince = nil
                lowYawSince = nil
                dt = 0.1
            } else {
                dt = rawDt
            }
        } else {
            dt = 0.1
        }
        lastYawTimestamp = timestamp

        let deadzoned = abs(degPerSec) < yawDeadzoneDegPerSec ? 0.0 : degPerSec
        let tau = 0.5
        let alpha = dt / (tau + dt)
        filteredYawRateDegPerSec += alpha * (deadzoned - filteredYawRateDegPerSec)

        yawDeltaHistory.append((timestamp: timestamp, signedDeltaDeg: filteredYawRateDegPerSec * dt))
        let cutoff = timestamp.addingTimeInterval(-yawCumulativeWindowSeconds)
        yawDeltaHistory.removeAll { $0.timestamp < cutoff }
        let netYawDeg = abs(yawDeltaHistory.reduce(0.0) { $0 + $1.signedDeltaDeg })

        if abs(filteredYawRateDegPerSec) >= yawEnterTurnDegPerSec {
            highYawSince = highYawSince ?? timestamp
            lowYawSince = nil
        } else {
            highYawSince = nil
        }

        if abs(filteredYawRateDegPerSec) < yawExitTurnDegPerSec {
            lowYawSince = lowYawSince ?? timestamp
        } else {
            lowYawSince = nil
        }

        let sustainedHighYaw = highYawSince.map { timestamp.timeIntervalSince($0) >= yawEnterHoldSeconds } ?? false
        let sustainedLowYaw = lowYawSince.map { timestamp.timeIntervalSince($0) >= yawExitHoldSeconds } ?? false

        if isGyroTurning && sustainedLowYaw {
            isGyroTurning = false
            yawDeltaHistory.removeAll()
        } else if !isGyroOverrideActive && (sustainedHighYaw || netYawDeg >= yawCumulativeThresholdDeg) {
            isGyroTurning = true
        }

        refreshTurningState(at: timestamp)
        return isTurning
    }

    /// 位置・速度サンプルを検証および平滑化し、表示用速度を返す
    func process(_ sample: SpeedSample) -> PaceFilterOutput {
        // 1. 基本精度・レンジチェック（拒否時は計測停止せず前回維持）
        guard sample.horizontalAccuracy >= 0,
              sample.horizontalAccuracy <= LocationConstants.maxTrackingHorizontalAccuracy,
              sample.speedMps.isFinite,
              sample.speedMps >= 0,
              sample.speedMps <= LocationConstants.maxDisplaySpeedMps else {
            return preservedOutput()
        }

        // 2. 座標差分速度算出と speedAccuracy チェック
        let impliedSpeed = computeImpliedSpeed(from: sample)
        guard isSpeedAccuracyAcceptable(sample: sample, impliedSpeed: impliedSpeed) else {
            return preservedOutput()
        }

        // ドップラー速度と座標移動速度の極端な乖離を除外
        if let implied = impliedSpeed,
           sample.speedMps > 2.0,
           abs(sample.speedMps - implied) > max(2.5, sample.speedMps * 0.6) {
            return preservedOutput()
        }

        // 3. GPSコース角による補助旋回検知およびジャイロ異常オーバーライド
        let courseDiffAbs = evaluateGpsCourseTurning(sample: sample)
        refreshTurningState(at: sample.timestamp)

        // 4. 旋回中は速度をクリアして異常タイム表示を防ぐ
        if isTurning {
            smoothedSpeedMps = nil
            pendingJumpCandidate = nil
            return PaceFilterOutput(displaySpeedMps: 0.0, isTurning: true, didAcceptSample: false)
        }

        // 5. 極低速カットオフ
        if sample.speedMps < LocationConstants.minDisplaySpeedMps {
            smoothedSpeedMps = nil
            pendingJumpCandidate = nil
            lastAcceptedSpeedTimestamp = sample.timestamp
            return PaceFilterOutput(displaySpeedMps: 0.0, isTurning: false, didAcceptSample: true)
        }

        // 6. 旋回復帰直後はクリーンサンプルで直接シードする
        if awaitingPostTurnRecovery {
            return handlePostTurnRecovery(
                sample: sample,
                impliedSpeed: impliedSpeed,
                courseDiffAbs: courseDiffAbs
            )
        }

        // 7. 直進時の加速度スパイク除外と EMA 平滑化
        return applySteadyStateSmoothing(sample: sample)
    }

    /// 最後の有効な速度更新から一定時間経過した場合に速度をクリアする
    func checkStaleness(at now: Date) -> Double? {
        guard let lastTime = lastAcceptedSpeedTimestamp else { return nil }
        guard now.timeIntervalSince(lastTime) >= LocationConstants.speedStaleTimeoutSeconds else {
            return nil
        }
        let hadPositiveSpeed = (smoothedSpeedMps ?? 0.0) > 0.0
        smoothedSpeedMps = nil
        pendingJumpCandidate = nil
        return hadPositiveSpeed ? 0.0 : nil
    }

    /// すべての内部状態を初期化する
    func reset() {
        isTurning = false
        isGyroTurning = false
        isGpsTurning = false
        isGyroOverrideActive = false

        filteredYawRateDegPerSec = 0.0
        lastYawTimestamp = nil
        highYawSince = nil
        lowYawSince = nil
        yawDeltaHistory.removeAll()

        lastValidCourseDegrees = nil
        lastValidCourseTimestamp = nil
        gpsHeadingHistory.removeAll()
        gpsTurnLowRateSince = nil
        gpsStraightSince = nil

        smoothedSpeedMps = nil
        lastAcceptedSpeedTimestamp = nil
        awaitingPostTurnRecovery = false
        postTurnRecoveryStartedAt = nil
        pendingJumpCandidate = nil
    }

    /// 2つの方位角の最短符号付き角度差 (-180...180) を返す
    static func shortestSignedAngleDiff(from a: Double, to b: Double) -> Double {
        var diff = (b - a).truncatingRemainder(dividingBy: 360.0)
        if diff > 180.0 { diff -= 360.0 }
        if diff < -180.0 { diff += 360.0 }
        return diff
    }

    // MARK: - Private Helpers

    private func preservedOutput() -> PaceFilterOutput {
        PaceFilterOutput(
            displaySpeedMps: isTurning ? 0.0 : (smoothedSpeedMps ?? 0.0),
            isTurning: isTurning,
            didAcceptSample: false
        )
    }

    private func computeImpliedSpeed(from sample: SpeedSample) -> Double? {
        guard let dist = sample.coordinateDeltaDistance,
              let dt = sample.coordinateDeltaTime,
              dist.isFinite, dist >= 0,
              dt.isFinite, dt >= 0.4, dt <= 3.5 else {
            return nil
        }
        return dist / dt
    }

    private func isSpeedAccuracyAcceptable(sample: SpeedSample, impliedSpeed: Double?) -> Bool {
        if sample.speedAccuracyMps > LocationConstants.maxValidSpeedAccuracyMps {
            return false
        }
        if sample.speedAccuracyMps < 0 {
            guard let implied = impliedSpeed else { return false }
            let tolerance = max(1.0, sample.speedMps * 0.25)
            return abs(sample.speedMps - implied) <= tolerance
        }
        return true
    }

    private func evaluateGpsCourseTurning(sample: SpeedSample) -> Double? {
        let hasValidCourse = sample.courseDegrees >= 0
            && sample.courseDegrees < 360
            && (sample.courseAccuracyDegrees < 0 || sample.courseAccuracyDegrees <= 30.0)
            && sample.speedMps >= LocationConstants.minDisplaySpeedMps

        guard hasValidCourse else {
            gpsStraightSince = nil
            isGyroOverrideActive = false
            if isGpsTurning,
               let lastCourseTime = lastValidCourseTimestamp,
               sample.timestamp.timeIntervalSince(lastCourseTime) > gpsCumulativeHeadingWindowSeconds {
                isGpsTurning = false
                gpsTurnLowRateSince = nil
                gpsHeadingHistory.removeAll()
            }
            return nil
        }

        var courseDiffAbs: Double? = nil
        if let prevCourse = lastValidCourseDegrees, let prevTime = lastValidCourseTimestamp {
            let dt = sample.timestamp.timeIntervalSince(prevTime)
            let signedDiff = Self.shortestSignedAngleDiff(from: prevCourse, to: sample.courseDegrees)
            courseDiffAbs = abs(signedDiff)

            if dt > gpsCumulativeHeadingWindowSeconds && isGpsTurning {
                isGpsTurning = false
                gpsTurnLowRateSince = nil
                gpsHeadingHistory.removeAll()
            }

            if dt >= 0.3 && dt <= 4.0 && !isGyroTurning {
                let turnRate = abs(signedDiff) / dt
                gpsHeadingHistory.append((timestamp: sample.timestamp, signedDeltaDeg: signedDiff))
                let cutoff = sample.timestamp.addingTimeInterval(-gpsCumulativeHeadingWindowSeconds)
                gpsHeadingHistory.removeAll { $0.timestamp < cutoff }
                let netGpsHeading = abs(gpsHeadingHistory.reduce(0.0) { $0 + $1.signedDeltaDeg })

                let triggeredCourseTurn = (turnRate >= gpsCourseTurnRateThresholdDegPerSec
                    && sample.speedMps < gpsCourseLowSpeedCutoffMps)
                    || netGpsHeading >= gpsCumulativeHeadingThresholdDeg

                if triggeredCourseTurn {
                    isGpsTurning = true
                    gpsTurnLowRateSince = nil
                    gpsStraightSince = nil
                } else if abs(signedDiff) < gpsCourseStraightDiffLimitDeg {
                    if netGpsHeading < 25.0 {
                        isGpsTurning = false
                        gpsTurnLowRateSince = nil
                    } else if isGpsTurning {
                        gpsTurnLowRateSince = gpsTurnLowRateSince ?? sample.timestamp
                        if let lowSince = gpsTurnLowRateSince,
                           sample.timestamp.timeIntervalSince(lowSince) >= gpsTurnExitHoldSeconds {
                            isGpsTurning = false
                            gpsTurnLowRateSince = nil
                            gpsHeadingHistory.removeAll()
                        }
                    }
                } else {
                    gpsTurnLowRateSince = nil
                }
            }

            // ジャイロ異常で旋回フラグが解除されない場合のGPS直進オーバーライド
            if abs(signedDiff) < gpsCourseStraightDiffLimitDeg && sample.speedMps >= straightOverrideMinSpeedMps {
                gpsStraightSince = gpsStraightSince ?? sample.timestamp
                if isGyroTurning,
                   let straightSince = gpsStraightSince,
                   sample.timestamp.timeIntervalSince(straightSince) >= straightOverrideHoldSeconds {
                    isGyroTurning = false
                    isGpsTurning = false
                    isGyroOverrideActive = true
                    filteredYawRateDegPerSec = 0.0
                    highYawSince = nil
                    lowYawSince = nil
                    yawDeltaHistory.removeAll()
                    gpsHeadingHistory.removeAll()
                }
            } else {
                gpsStraightSince = nil
                isGyroOverrideActive = false
            }
        }

        lastValidCourseDegrees = sample.courseDegrees
        lastValidCourseTimestamp = sample.timestamp
        return courseDiffAbs
    }

    private func refreshTurningState(at timestamp: Date) {
        let newTurning = isGyroTurning || isGpsTurning
        if newTurning && !isTurning {
            smoothedSpeedMps = nil
            pendingJumpCandidate = nil
            awaitingPostTurnRecovery = true
            postTurnRecoveryStartedAt = nil
            // 旋回前の方位履歴を残すと直線復帰直後に角度差180度で誤検知するためリセット
            gpsHeadingHistory.removeAll()
            lastValidCourseDegrees = nil
            lastValidCourseTimestamp = nil
            gpsTurnLowRateSince = nil
        } else if !newTurning && isTurning {
            postTurnRecoveryStartedAt = timestamp
            // 旋回解除時にコース履歴を初期化し、復帰直後の初回サンプル判定をクリーンにする
            gpsHeadingHistory.removeAll()
            lastValidCourseDegrees = nil
            lastValidCourseTimestamp = nil
            gpsTurnLowRateSince = nil
        }
        isTurning = newTurning
    }

    private func handlePostTurnRecovery(
        sample: SpeedSample,
        impliedSpeed: Double?,
        courseDiffAbs: Double?
    ) -> PaceFilterOutput {
        if let startedAt = postTurnRecoveryStartedAt,
           sample.timestamp.timeIntervalSince(startedAt) >= postTurnRecoveryTimeoutSeconds {
            awaitingPostTurnRecovery = false
            postTurnRecoveryStartedAt = nil
            return seedSpeed(sample: sample)
        }

        let hasGoodSpeedAcc = sample.speedAccuracyMps >= 0
            && sample.speedAccuracyMps <= LocationConstants.postTurnMaxSpeedAccuracyMps
        let matchesImplied = impliedSpeed.map { abs(sample.speedMps - $0) <= 1.0 } ?? false
        let courseStable = courseDiffAbs.map { $0 < postTurnMaxCourseDiffDeg } ?? true

        guard (hasGoodSpeedAcc || matchesImplied) && courseStable else {
            return PaceFilterOutput(displaySpeedMps: 0.0, isTurning: false, didAcceptSample: false)
        }

        awaitingPostTurnRecovery = false
        postTurnRecoveryStartedAt = nil
        return seedSpeed(sample: sample)
    }

    private func applySteadyStateSmoothing(sample: SpeedSample) -> PaceFilterOutput {
        guard let prevSmoothed = smoothedSpeedMps,
              let prevTime = lastAcceptedSpeedTimestamp else {
            return seedSpeed(sample: sample)
        }

        if let candidate = pendingJumpCandidate,
           sample.timestamp.timeIntervalSince(candidate.timestamp) <= 3.0,
           abs(sample.speedMps - candidate.speedMps) <= 1.0 {
            // 2サンプル連続で一致する速度変化は実態の変化とみなし直接追従
            return seedSpeed(sample: sample)
        }

        let dt = sample.timestamp.timeIntervalSince(prevTime)
        if dt > 0 && dt <= 3.0 {
            let accel = abs(sample.speedMps - prevSmoothed) / dt
            if accel > LocationConstants.maxPlausibleAccelerationMps2 {
                pendingJumpCandidate = (speedMps: sample.speedMps, timestamp: sample.timestamp)
                return PaceFilterOutput(displaySpeedMps: prevSmoothed, isTurning: false, didAcceptSample: false)
            }
        } else if dt > 3.0 {
            return seedSpeed(sample: sample)
        }

        pendingJumpCandidate = nil
        let next = emaAlpha * sample.speedMps + (1.0 - emaAlpha) * prevSmoothed
        smoothedSpeedMps = next
        lastAcceptedSpeedTimestamp = sample.timestamp
        return PaceFilterOutput(displaySpeedMps: next, isTurning: false, didAcceptSample: true)
    }

    private func seedSpeed(sample: SpeedSample) -> PaceFilterOutput {
        smoothedSpeedMps = sample.speedMps
        lastAcceptedSpeedTimestamp = sample.timestamp
        pendingJumpCandidate = nil
        return PaceFilterOutput(displaySpeedMps: sample.speedMps, isTurning: false, didAcceptSample: true)
    }
}
