import Foundation
import Testing
@testable import RowPilot

struct PaceSpeedFilterTests {

    private func makeSample(
        at timestamp: Date,
        speedMps: Double,
        speedAccuracyMps: Double = 0.5,
        horizontalAccuracy: Double = 5.0,
        courseDegrees: Double = 0.0,
        courseAccuracyDegrees: Double = 10.0,
        coordDist: Double? = nil,
        coordTime: TimeInterval? = nil
    ) -> SpeedSample {
        SpeedSample(
            timestamp: timestamp,
            speedMps: speedMps,
            speedAccuracyMps: speedAccuracyMps,
            horizontalAccuracy: horizontalAccuracy,
            courseDegrees: courseDegrees,
            courseAccuracyDegrees: courseAccuracyDegrees,
            coordinateDeltaDistance: coordDist,
            coordinateDeltaTime: coordTime
        )
    }

    @Test func extremelyLowSpeedProducesDashPace() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        for (idx, speed) in [0.05, 0.2, 0.6].enumerated() {
            let t = base.addingTimeInterval(Double(idx))
            let output = filter.process(makeSample(at: t, speedMps: speed, coordDist: speed, coordTime: 1.0))
            #expect(output.displaySpeedMps == 0.0)
            #expect(output.isTurning == false)
            #expect(PaceFormatter.formatPace(fromSpeedKmPerHour: output.displaySpeedMps * 3.6) == "--:--")
        }
    }

    @Test func rejectsUnrealisticSpeedSpikesAndCrossCheckDivergence() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        let out0 = filter.process(makeSample(at: base, speedMps: 4.0))
        #expect(out0.displaySpeedMps == 4.0)

        let out1 = filter.process(makeSample(at: base.addingTimeInterval(1), speedMps: 4.0, coordDist: 4.0, coordTime: 1.0))
        #expect(out1.displaySpeedMps == 4.0)

        // 急加速スパイク (1秒で 4.0 -> 8.0 m/s) を除外
        let accelSpike = filter.process(makeSample(at: base.addingTimeInterval(2), speedMps: 8.0, coordDist: 4.0, coordTime: 1.0))
        #expect(accelSpike.didAcceptSample == false)
        #expect(accelSpike.displaySpeedMps == 4.0)

        // 上限超過スパイク (15.0 m/s) を除外
        let overLimit = filter.process(makeSample(at: base.addingTimeInterval(3), speedMps: 15.0, coordDist: 4.0, coordTime: 1.0))
        #expect(overLimit.didAcceptSample == false)
        #expect(overLimit.displaySpeedMps == 4.0)

        // ドップラー速度と座標差分速度の極端な乖離を除外
        let diverged = filter.process(makeSample(at: base.addingTimeInterval(4), speedMps: 6.5, coordDist: 1.0, coordTime: 1.0))
        #expect(diverged.didAcceptSample == false)
        #expect(diverged.displaySpeedMps == 4.0)
    }

    @Test func rejectsLowAccuracyWithoutStopping() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        _ = filter.process(makeSample(at: base, speedMps: 4.0))

        // 水平精度悪化 (35m) は無視して前回値を維持
        let poorHoriz = filter.process(makeSample(at: base.addingTimeInterval(1), speedMps: 0.2, horizontalAccuracy: 35.0))
        #expect(poorHoriz.didAcceptSample == false)
        #expect(poorHoriz.displaySpeedMps == 4.0)

        // 速度精度悪化 (4.0 m/s) も無視して前回値を維持
        let poorSpeedAcc = filter.process(makeSample(at: base.addingTimeInterval(2), speedMps: 1.0, speedAccuracyMps: 4.0))
        #expect(poorSpeedAcc.didAcceptSample == false)
        #expect(poorSpeedAcc.displaySpeedMps == 4.0)

        // 精度回復後は正常に継続
        let recovered = filter.process(makeSample(at: base.addingTimeInterval(3), speedMps: 4.0, speedAccuracyMps: 0.5, horizontalAccuracy: 5.0))
        #expect(recovered.didAcceptSample == true)
        #expect(recovered.displaySpeedMps == 4.0)
    }

    @Test func handlesNegativeSpeedAccuracyWithCoordinateFallback() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        // 座標差分と整合する speedAccuracy == -1 は許容
        let validFallback = filter.process(makeSample(
            at: base,
            speedMps: 3.8,
            speedAccuracyMps: -1.0,
            coordDist: 3.7,
            coordTime: 1.0
        ))
        #expect(validFallback.didAcceptSample == true)
        #expect(validFallback.displaySpeedMps == 3.8)

        // 座標差分と乖離する speedAccuracy == -1 は拒否
        let badFallback = filter.process(makeSample(
            at: base.addingTimeInterval(1),
            speedMps: 3.8,
            speedAccuracyMps: -1.0,
            coordDist: 0.5,
            coordTime: 1.0
        ))
        #expect(badFallback.didAcceptSample == false)
        #expect(badFallback.displaySpeedMps == 3.8)
    }

    @Test func pivotTurnAndImmediateCleanRecovery() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        // 直進 (4.0 m/s, 北向き 0度)
        let s0 = filter.process(makeSample(at: base, speedMps: 4.0, courseDegrees: 0.0, coordDist: 4.0, coordTime: 1.0))
        #expect(s0.displaySpeedMps == 4.0)
        #expect(s0.isTurning == false)

        let s1 = filter.process(makeSample(at: base.addingTimeInterval(1.0), speedMps: 4.0, courseDegrees: 0.0, coordDist: 4.0, coordTime: 1.0))
        #expect(s1.displaySpeedMps == 4.0)

        // 180度旋回フェーズ: 10Hzでヨー角速度 25 deg/s を2.0秒入力
        for step in 1...20 {
            let t = base.addingTimeInterval(1.0 + Double(step) * 0.1)
            filter.updateYawRate(degPerSec: 25.0, at: t)
        }
        let midTurn = filter.process(makeSample(at: base.addingTimeInterval(3.0), speedMps: 0.3, courseDegrees: 90.0, coordDist: 0.3, coordTime: 1.0))
        #expect(midTurn.isTurning == true)
        #expect(midTurn.displaySpeedMps == 0.0)

        // 旋回終了: ヨー角速度 0 deg/s を入力して旋回解除まで進める
        var exitTime = base.addingTimeInterval(3.0)
        for step in 1...30 {
            exitTime = base.addingTimeInterval(3.0 + Double(step) * 0.1)
            let turning = filter.updateYawRate(degPerSec: 0.0, at: exitTime)
            if !turning {
                break
            }
        }
        #expect(filter.isTurning == false)

        // 旋回終了直後の不安定サンプル (speedAccuracy = 2.2) は弾く
        let noisyPostTurn = filter.process(makeSample(
            at: exitTime.addingTimeInterval(0.5),
            speedMps: 1.1,
            speedAccuracyMps: 2.2,
            courseDegrees: 180.0,
            coordDist: 3.5,
            coordTime: 1.0
        ))
        #expect(noisyPostTurn.didAcceptSample == false)
        #expect(noisyPostTurn.displaySpeedMps == 0.0)

        // 直線復帰後の初回クリーンサンプル (3.6 m/s) で過去の低速に引きずられず即復帰
        let cleanPostTurn = filter.process(makeSample(
            at: exitTime.addingTimeInterval(1.5),
            speedMps: 3.6,
            speedAccuracyMps: 0.6,
            courseDegrees: 180.0,
            coordDist: 3.6,
            coordTime: 1.0
        ))
        #expect(cleanPostTurn.didAcceptSample == true)
        #expect(abs(cleanPostTurn.displaySpeedMps - 3.6) < 0.001)
    }

    @Test func postTurnRecoveryTimeoutPreventsDeadlock() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        // ジャイロで旋回入り -> 旋回解除
        for step in 0...15 {
            filter.updateYawRate(degPerSec: 25.0, at: base.addingTimeInterval(Double(step) * 0.1))
        }
        #expect(filter.isTurning == true)

        var exitTime = base
        for step in 1...35 {
            let t = base.addingTimeInterval(1.5 + Double(step) * 0.1)
            if !filter.updateYawRate(degPerSec: 0.0, at: t) {
                exitTime = t
                break
            }
        }
        #expect(filter.isTurning == false)

        // 並精度サンプル (speedAccuracy = 2.0, coordDist = nil) が続く場合
        let held1 = filter.process(makeSample(at: exitTime.addingTimeInterval(1.0), speedMps: 3.4, speedAccuracyMps: 2.0, courseDegrees: 180.0))
        #expect(held1.didAcceptSample == false)
        #expect(held1.displaySpeedMps == 0.0)

        // 3.0秒経過でタイムアウト復帰し永久 --:-- にならない
        let timedOutRecovery = filter.process(makeSample(at: exitTime.addingTimeInterval(3.1), speedMps: 3.4, speedAccuracyMps: 2.0, courseDegrees: 180.0))
        #expect(timedOutRecovery.didAcceptSample == true)
        #expect(abs(timedOutRecovery.displaySpeedMps - 3.4) < 0.001)
    }

    @Test func consistentAccelerationChangeOverridesSpikeGuard() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        _ = filter.process(makeSample(at: base, speedMps: 2.0))

        // 1回目の急変は保留して前回値を維持
        let firstJump = filter.process(makeSample(at: base.addingTimeInterval(1.0), speedMps: 6.0, coordDist: 6.0, coordTime: 1.0))
        #expect(firstJump.didAcceptSample == false)
        #expect(firstJump.displaySpeedMps == 2.0)

        // 2回目も一貫した速度であれば実態変化として即追従
        let secondConsistent = filter.process(makeSample(at: base.addingTimeInterval(2.0), speedMps: 6.1, coordDist: 6.1, coordTime: 1.0))
        #expect(secondConsistent.didAcceptSample == true)
        #expect(abs(secondConsistent.displaySpeedMps - 6.1) < 0.001)
    }

    @Test func gentleRiverCurveDoesNotTriggerTurn() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        var lastOutput: PaceFilterOutput?
        for tenth in 0...100 {
            let t = base.addingTimeInterval(Double(tenth) * 0.1)
            let turning = filter.updateYawRate(degPerSec: 6.0, at: t)
            #expect(turning == false)

            if tenth % 10 == 0 {
                let sec = tenth / 10
                let course = (Double(sec) * 6.0).truncatingRemainder(dividingBy: 360.0)
                let output = filter.process(makeSample(
                    at: t,
                    speedMps: 4.0,
                    courseDegrees: course,
                    coordDist: sec == 0 ? nil : 4.0,
                    coordTime: sec == 0 ? nil : 1.0
                ))
                lastOutput = output
                #expect(output.isTurning == false)
                #expect(output.displaySpeedMps > 3.5)
            }
        }
        #expect(lastOutput != nil)
    }

    @Test func gyroBiasStuckOverriddenByStraightGps() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        // ジャイロのドリフト/固着を模擬して旋回フラグを立てる
        for step in 0...15 {
            filter.updateYawRate(degPerSec: 20.0, at: base.addingTimeInterval(Double(step) * 0.1))
        }
        #expect(filter.isTurning == true)

        // GPS上で 3.5 m/s・一定方位で 3秒以上直進継続するとジャイロ旋回フラグが解除される
        for sec in 2...6 {
            let t = base.addingTimeInterval(Double(sec))
            // ジャイロは依然として誤った高角速度を返し続ける想定
            filter.updateYawRate(degPerSec: 18.0, at: t.addingTimeInterval(-0.1))
            let output = filter.process(makeSample(
                at: t,
                speedMps: 3.5,
                speedAccuracyMps: 0.5,
                courseDegrees: 90.0,
                coordDist: 3.5,
                coordTime: 1.0
            ))
            if sec == 6 {
                #expect(output.isTurning == false)
                #expect(output.displaySpeedMps > 0)
            }
        }
    }

    @Test func staleTimeoutResetsOldSpeed() {
        let filter = PaceSpeedFilter()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        let initial = filter.process(makeSample(at: base, speedMps: 4.0))
        #expect(initial.displaySpeedMps == 4.0)

        #expect(filter.checkStaleness(at: base.addingTimeInterval(3.0)) == nil)
        #expect(filter.checkStaleness(at: base.addingTimeInterval(4.1)) == 0.0)

        // 鮮度切れ後は次回正常サンプルで過去値に引きずられず直接シードされる
        let resumed = filter.process(makeSample(at: base.addingTimeInterval(5.0), speedMps: 3.2))
        #expect(resumed.didAcceptSample == true)
        #expect(abs(resumed.displaySpeedMps - 3.2) < 0.001)
    }

    @Test func paceFormatterBounds() {
        #expect(PaceFormatter.formatPace(fromSpeedKmPerHour: 36.0) == "--:--") // 10.0 m/s > maxDisplaySpeedMps
        #expect(PaceFormatter.formatPace(fromSpeedKmPerHour: 32.4) == "0:55")  // 9.0 m/s -> 55.55s
        #expect(PaceFormatter.formatPace(fromSpeedKmPerHour: 0.0) == "--:--")
        #expect(PaceFormatter.formatPace(fromSpeedKmPerHour: 1.0) == "--:--")

        #expect(PaceFormatter.formatPace(seconds: 50.0) == "0:50")
        #expect(PaceFormatter.formatPace(seconds: 49.9) == "--:--")
        #expect(PaceFormatter.formatPace(seconds: 599.0) == "9:59")
        #expect(PaceFormatter.formatPace(seconds: 600.0) == "--:--")
        #expect(PaceFormatter.formatPace(seconds: .nan) == "--:--")
        #expect(PaceFormatter.formatPace(seconds: .infinity) == "--:--")
        #expect(PaceFormatter.formatPace(seconds: -5.0) == "--:--")

        #expect(PaceFormatter.formatAveragePace(elapsedTime: 100.0, distanceMeters: 5.0) == "--:--")
        #expect(PaceFormatter.formatAveragePace(elapsedTime: 120.0, distanceMeters: 500.0) == "2:00")
    }

    @Test func motionManagerProjectsVerticalYawRegardlessOfTilt() {
        let manager = MotionManager()
        var receivedRates: [Double] = []
        manager.onYawRateUpdated = { rate, _ in
            receivedRates.append(rate)
        }

        // 重力軸方向に 0.5 rad/s (約 28.65 deg/s) で回転する斜め設置を模擬
        let angle = Double.pi / 4.0
        let gx = 0.0
        let gy = -cos(angle)
        let gz = -sin(angle)
        let targetRadPerSec = 0.5
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        for i in 0..<5 {
            manager.processMotionSample(
                accX: 0.0,
                accY: 0.0,
                accZ: 0.0,
                rotX: gx * targetRadPerSec,
                rotY: gy * targetRadPerSec,
                rotZ: gz * targetRadPerSec,
                gravX: gx,
                gravY: gy,
                gravZ: gz,
                at: base.addingTimeInterval(Double(i) * 0.02)
            )
        }

        #expect(receivedRates.count == 1)
        let expectedDegPerSec = targetRadPerSec * 180.0 / .pi
        #expect(abs(receivedRates[0] - expectedDegPerSec) < 0.01)
    }
}
