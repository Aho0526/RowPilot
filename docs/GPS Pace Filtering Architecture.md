# RowPilot GPS Pace Filtering & Turn Protection Architecture

### Overview
RowPilot computes real-time 500m pace and distance in RowMode using the iPhone's built-in GPS (`CLLocationManager`) fused with 3-axis gyroscope and gravity data (`CMMotionManager`).
During on-water rowing, sharp maneuvers such as 180-degree pivot turns cause near-zero linear velocity, residual GPS Doppler drift, `distanceFilter` update stalls, and delayed Kalman filter re-convergence. Without dedicated filtering, these effects produce implausible 500m pace readings (such as `25:00` or `0:20`) that linger on screen even after resuming straight rowing.

RowPilot resolves this by decoupling continuous 1 Hz velocity estimation from distance accumulation, fusing vertical-axis yaw rate for immediate turn detection, validating samples through a multi-stage filter (`PaceSpeedFilter`), and seeding directly on the first clean post-turn sample — while **never** automatically pausing or stopping an active workout session when GPS degrades or drops.

---

## 1. Problem Statement & Rowing Physics
### Why Unfiltered GPS Fails During Turns
1. **Extreme Low-Speed Divergence**: When a shell pivots in place, boat speed drops near zero while GPS Doppler noise yields small positive residuals (`0.05–0.5 m/s`), converting to `16:40–166:40 /500m`. Conversely, transient position jumps create unrealistic spikes (`0:20 /500m`).
2. **`distanceFilter` Update Stalls**: With a distance-based filter (e.g., `5 m`), a slow or turning boat does not emit location updates until it translates linearly by `5 m`, freezing the last corrupted pace on screen for up to 10+ seconds.
3. **Post-Turn Kalman Lag & EMA Drag**: After a 180-degree reversal, iOS's internal velocity estimator takes 1–3 seconds to re-converge along the new heading. Feeding those noisy transitional values into an exponential moving average (EMA) drags down the displayed pace after straight rowing resumes.

---

## 2. Sensor & Location Configuration
### Continuous Velocity vs. Throttled Distance Pipelines
During active RowMode tracking (`LocationManager.isTracking == true`), RowPilot separates speed calculation from distance and track recording:

| Pipeline | Purpose | Update Strategy | Minimum Threshold |
|---|---|---|---|
| **Velocity Pipeline** | Real-time 500m Pace | Continuous 1 Hz (`kCLLocationAccuracyBestForNavigation`, `kCLDistanceFilterNone`, `.fitness`) | 4.0 s staleness timeout |
| **Distance / Route Pipeline** | `totalDistance` & `routePoints` | Distance-anchored thinning | `5.0 m` straight / `max(10.0, horizontalAccuracy)` during turns or stops |

- **Idle Power Saving**: Outside active workouts (`isTracking == false`), `LocationManager` reverts to `kCLLocationAccuracyHundredMeters`, `distanceFilter = 500`, and `activityType = .other`.
- **Tide / Weather Protection**: `previousLocation` only updates on initial fix or valid distance-anchor advances (not at 1 Hz), and `TideManager.findNearestStation` skips re-sorting the 239 stations within 500 m of the prior lookup.

### Orientation-Independent Yaw Rate Extraction
`MotionManager` reuses its existing 50 Hz `CMDeviceMotion` stream (no additional sensor power overhead) to project the 3-axis angular velocity `rotationRate` onto the normalized `gravity` vector:

```
|g| = sqrt(gx² + gy² + gz²)
yawRate_rad = (rx·gx + ry·gy + rz·gz) / |g|
yawRate_deg = yawRate_rad × (180 / π)
```

- Because the projection uses the gravity unit vector, horizontal-plane turn detection works regardless of how the phone is mounted or tilted in the boat.
- Samples are averaged in batches of **5** (downsampled from **50 Hz → 10 Hz**) and delivered via a non-`@Published` callback (`onYawRateUpdated`) so SwiftUI views do not re-render at sensor rate.

---

## 3. Multi-Stage Speed Validation (`PaceSpeedFilter`)
Each incoming GPS fix is evaluated chronologically before updating displayed speed:

| Stage | Condition / Rule | Action on Failure |
|---|---|---|
| **1. Timestamp & Validity** | `abs(age) < 10 s`, `horizontalAccuracy >= 0` | Ignore fix (`currentGPSAccuracy = nil`); keep session running |
| **2. Horizontal Accuracy** | `horizontalAccuracy <= 20.0 m` | Reject speed update; preserve previous valid speed |
| **3. Plausible Speed Bounds** | `0 <= speedMps <= 9.0 m/s` (≈ `0:55 /500m`) | Reject speed spike; preserve previous valid speed |
| **4. Speed Accuracy** | `speedAccuracyMps <= 2.5 m/s` (if `< 0`, coordinate-implied speed over `0.4–3.5 s` must match within `max(1.0, speedMps × 0.25)`) | Reject unreliable velocity |
| **5. Coordinate Cross-Check** | When `speedMps > 2.0 m/s` and `0.4 <= dt <= 3.5 s`, `|speedMps - impliedSpeed| <= max(2.5, speedMps × 0.6)` | Reject Doppler divergence |
| **6. Acceleration Spike Guard** | Steady-state `|Δv| / Δt <= 3.5 m/s²` (unless confirmed by 2 consecutive consistent samples within `1.0 m/s`) | Hold previous speed for 1 sample |

### Low-Speed Cutoff & EMA Smoothing
- **Low-Speed Cutoff**: Speeds below `minDisplaySpeedMps = 500.0 / 599.0` (`≈ 0.835 m/s`, slower than `9:59 /500m`) reset `smoothedSpeedMps` to `nil` and output `0.0 m/s` (`--:--`).
- **Steady-State EMA**: Valid straight-line speeds are smoothed with `α = 0.4` (`v_smoothed = 0.4 · v_raw + 0.6 · v_prev`) to dampen intra-stroke velocity oscillation while keeping response crisp.

---

## 4. Turn Detection & Clean Post-Turn Recovery
### Gyroscope Vertical-Axis Turn Detector
1. **Deadzone**: `|yawRate| < 3.0 °/s` is zeroed to reject stationary sensor bias.
2. **1st-Order Low-Pass Filter**: `τ = 0.5 s`, `α = dt / (τ + dt)` suppresses wave slap and seat-slam transients.
3. **Turn Entry**:
   - Filtered `|yawRate| >= 15.0 °/s` sustained for `>= 0.5 s`, **OR**
   - Net signed yaw integration over a `4.0 s` sliding window `>= 45.0°`.
4. **Gentle River Curve Rejection**: A typical rowing shell rounding a `30–50 m` river bend at `4.0 m/s` experiences `4.6–7.6 °/s` (`~18–30°` over 4 s), remaining well below both thresholds so pace stays visible.
5. **Turn Exit**: Filtered `|yawRate| < 6.0 °/s` sustained for `>= 1.2 s` clears `isGyroTurning` and resets the yaw history window.

### GPS Course Backup & Gyro-Bias Override
- **Course Backup**: For devices or states without gyro excitation, valid GPS courses (`0 <= course < 360`, `courseAccuracy < 0 || <= 30°`, `speed >= minDisplaySpeedMps`) trigger `isGpsTurning` if course rate `>= 15.0 °/s` at speeds `< 2.5 m/s`, or cumulative signed heading change over `4.0 s >= 60.0°`.
- **Anti-Stuck Gyro Override**: If `isGyroTurning` remains active while GPS reports steady speed `>= 2.5 m/s` and heading change `< 12.0°` continuously for `>= 3.0 s`, `isGyroTurning` is overridden (`isGyroOverrideActive = true`) until speed drops or heading changes.

### Clean Post-Turn Seeding (No EMA Drag)
- On turn entry, `smoothedSpeedMps` is cleared to `nil`, displayed pace becomes `--:--`, and `awaitingPostTurnRecovery` is armed. Both pre-turn and exit GPS heading histories are flushed so a 180-degree reversal cannot falsely re-trigger turn detection.
- After exiting the turn, noisy transitional samples are held back until the **first clean sample** satisfies:
  - `speedAccuracyMps` in `0...1.5 m/s` (or coordinate-implied speed matches within `1.0 m/s`), **AND**
  - Course change `< 20.0°`.
- That first clean sample **directly seeds** `smoothedSpeedMps = sample.speedMps`, eliminating drag from turn-phase speeds.
- **Recovery Timeout Failsafe**: If no strictly high-accuracy sample arrives within `3.0 s` of turn exit, `awaitingPostTurnRecovery` expires and seeds on the next valid sample so pace display never deadlocks at `--:--`.

---

## 5. Staleness Protection, Pace Formatting & Non-Stopping Guarantee
### 4-Second Staleness Timer
While `LocationManager.isTracking == true`, a 1.0-second `RunLoop.main` `.common`-mode timer calls `paceSpeedFilter.checkStaleness(at:)`. If `>= 4.0 s` elapse without an accepted speed update (e.g., passing under a bridge or stopping), `smoothedSpeedMps` clears and `currentSpeed` resets to `0.0` (`--:--`).

### Shared Bounds Guard (`PaceFormatter`)
Both `PortraitView` and `LandscapeView` format instantaneous and average pace through `PaceFormatter`:
- Valid displayed 500m pace range: **`0:50` (`50.0 s`) to `9:59` (`599.0 s`)**. Out-of-range, `NaN`, or infinite values render `--:--`.
- Average pace requires `distanceMeters >= 10.0 m` and `elapsedTime > 0` before displaying a numeric value.

### Non-Stopping Session Guarantee
RowPilot strictly avoids automatic workout pause or termination on GPS anomalies. Poor accuracy, lost fixes, speed spikes, turns, and staleness timeouts only gate pace display and distance increments; `AppViewModel.isSessionActive`, `AppViewModel.isRecording`, `elapsedTime`, and `LocationManager.isTracking` continue uninterrupted until the user explicitly taps Pause or Stop.

---

## 6. System Summary

```
CMDeviceMotion (50 Hz)                         CLLocationManager (1 Hz, .bestForNavigation, .fitness)
  rotationRate · gravity/|gravity|               speed, speedAccuracy, horizontalAccuracy, course
        │                                                  │
        ▼ (5-sample avg → 10 Hz)                           ▼
  Vertical Yaw Rate (deg/s)                   Multi-Stage Validation (accuracy, bounds, Doppler/pos check)
        │                                                  │
        └──────────────┬───────────────────────────────────┘
                       ▼
                 Turn Detector (Gyro LPF ≥15°/s or ≥45°/4s | GPS Course Backup)
                       │
         ┌─────────────┴─────────────┐
         │ Turning                   │ Straight
         ▼                           ▼
  Clear EMA buffer            Post-turn? ──Yes──► Wait clean sample (acc ≤1.5 m/s or pos match, ≤3s failsafe)
  Output 0.0 (--:--)                 │                     │
                                     No                    ▼
                                     │              Direct Seed (no drag)
                                     ▼                     │
                            Steady EMA (α=0.4) ◄───────────┘
                                     │
         4.0 s Staleness Timer ──────┤
                                     ▼
                         PaceFormatter (0:50 – 9:59) ──► PortraitView / LandscapeView

  [Independent Distance Pipeline] 5m straight / max(10m, acc) turning → totalDistance & routePoints
```

---

## 7. Privacy & Hardware Requirements
| Item | Detail |
|---|---|
| **Hardware Required** | iPhone built-in GPS & gyroscope/accelerometer (`CoreLocation` + `CoreMotion`) |
| **External Sensor** | Not required |
| **Network Connection** | Not required for pace filtering or turn detection |
| **Session Continuity** | GPS errors or turns never stop or pause active workout recording |
| **Data Processing** | All filtering and turn detection run strictly on-device |

---

<hr>Version: 1.0<br>
Author: Kaito Nakahira / Antigravity AI<br>
Date: 2026-12-02
