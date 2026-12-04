# RowPilot Stroke Rate Detection Architecture

### Overview
RowPilot measures stroke rate (SPM — Strokes Per Minute) using the iPhone's built-in accelerometer, requiring no external hardware.
The algorithm is inspired by peer-reviewed rowing biomechanics research and established commercial implementations, and is designed to work regardless of how the phone is mounted on the boat. It also supports user-adjustable motion sensitivity for adapting to different boat classes, water conditions, and rowing styles.

---

## 1. Physical Principle
### Boat Acceleration Pattern
During a rowing stroke cycle, the boat's longitudinal (forward) acceleration follows a characteristic waveform:

| Phase | Acceleration |
|---|---|
| Drive (catch → finish) | **Positive** — Blade in water, boat accelerates |
| Recovery (finish → catch) | **Negative** — Rower's body moves forward, boat decelerates |

The **catch** — the moment the blade enters the water and drive begins — corresponds to the transition from a negative trough to a positive phase (negative-to-positive zero-crossing).

### References
- **CrewNerd** (performancephones.com): Monitors characteristic patterns in horizontal boat acceleration to detect the catch
- **NK SpeedCoach**: Identifies the "negative peak (minimum)" at the recovery-to-drive transition
- **Academic research** (Rowing in Motion / RUG): Uses zero-crossings after low-pass filtering to classify catch and finish
- **Open Rowing Monitor** (github.com/laberning/openrowingmonitor): Manages drive/recovery phases via a finite state machine

---

## 2. Sensor Configuration
### Device Motion (CMMotionManager)
RowPilot uses Apple's `CMMotionManager` with device motion updates (gravity-corrected acceleration) rather than raw accelerometer data.

- **Sampling Rate**: **50 Hz** (20ms interval)
- **Data Types**:
  - `userAcceleration` — linear acceleration with gravity removed (used for stroke detection)
  - `rotationRate` & `gravity` — shared from the same 50 Hz stream to compute vertical-axis yaw angular velocity `(rotationRate · gravity) / |gravity|`, downsampled to **10 Hz** (5-sample average) and forwarded to `LocationManager` / `PaceSpeedFilter` via the non-`@Published` `onYawRateUpdated` callback for turn detection without extra sensor overhead.

---

## 3. Signal Processing & Dynamic Axis Selection
### Per-Axis 2nd-Order Butterworth Low-Pass Filter
Raw accelerometer data contains high-frequency noise from water, vibration, and handling. A 2nd-order Butterworth low-pass filter suppresses noise above 3 Hz while preserving the stroke-frequency signal (typical rowing: 0.3–1.5 Hz / 18–90 SPM).

Each axis (`x`, `y`, `z`) maintains its own independent filter state and is filtered continuously on every sample. Filtering all three axes in parallel avoids transient spikes when the active axis switches.

#### Filter Specification
| Parameter | Value |
|---|---|
| Filter Type | 2nd-order Butterworth IIR |
| Cutoff Frequency | 3 Hz |
| Sampling Frequency | 50 Hz |
| Design Method | Bilinear transform |

#### Difference Equation
```
y[n] = b0·x[n] + b1·x[n−1] + b2·x[n−2] − a1·y[n−1] − a2·y[n−2]
```

| Coefficient | Value |
|---|---|
| b0 | 0.02008337 |
| b1 | 0.04016673 |
| b2 | 0.02008337 |
| a1 | −1.56101808 |
| a2 | 0.64135154 |

### Dynamic Axis Selection with Hysteresis
Since the phone can be mounted in any orientation, RowPilot does not assume a fixed axis. Instead, it continuously tracks the exponential moving average (EMA) of the **filtered** signal amplitude across all three axes and selects the most active one with hysteresis to avoid rapid axis oscillation.

```
α = 0.02  (time constant ≈ 1 second at 50 Hz)
varianceX = varianceX × (1 − α) + |filtered.x| × α
varianceY = varianceY × (1 − α) + |filtered.y| × α
varianceZ = varianceZ × (1 − α) + |filtered.z| × α

bestAxis = argmax(varianceX, varianceY, varianceZ)
if bestAxis != activeAxis && variance[bestAxis] > variance[activeAxis] × 1.05:
    activeAxis = bestAxis
    reset strokePhase to Idle (and polarity candidate if not yet confirmed)
```

This 5% switching hysteresis keeps detection stable while remaining responsive to phone rotation or arbitrary mounting directions — horizontal, vertical, or angled.

---

## 4. Catch Detection — Finite State Machine & Sensitivity
### Polarity Auto-Detection
Depending on mounting orientation, the longitudinal drive impulse can appear as either a positive or negative value along the active axis. Rather than trusting a single sample spike, RowPilot requires **3 consecutive filtered samples** exceeding `catchThreshold` with the same sign to provisionally set `strokePolarity` (`+1.0` or `−1.0`).

- Once **2 strokes** are registered (`strokeCount >= 2`), polarity is locked (`isPolarityConfirmed = true`) for the session.
- If no stroke is confirmed within **3.0 s** before the first stroke (or **6.5 s** after a single stroke), polarity resets and re-evaluates.

### Finite State Machine Overview
The polarized filtered signal (`polarizedSignal = filteredActive × strokePolarity`) is processed by a 3-state finite state machine that tracks the stroke phase and identifies the catch event.

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> InTrough : polarizedSignal < −threshold
    Idle --> InDrive : polarizedSignal > +threshold
    InTrough --> InDrive : polarizedSignal >= −zeroCrossHysteresis\n→ Register Catch (at trough minimum)
    InTrough --> Idle : |polarizedSignal| < threshold\nfor > 4.0 s (timeout)
    InDrive --> Idle : polarizedSignal < zeroCrossHysteresis
```

### States
| State | Description |
|---|---|
| `Idle` | Signal within threshold; no active stroke phase |
| `InTrough` | Signal has entered the negative trough; tracking minimum value and timestamp |
| `InDrive` | Signal is in the positive drive phase |

### Parameters & Configurable Motion Sensitivity
RowPilot allows users to adjust the **Motion Sensitivity (`accelerationThreshold`)** directly in the RowMode display settings slider (`MotionSensitivitySliderView`). Updates are observed via Combine (`SettingsManager`) and applied to `MotionManager` in real time.

| Parameter | Value | Description |
|---|---|---|
| Catch Threshold (`accelerationThreshold`) | **0.10 G** (default) | Minimum acceleration magnitude to enter a trough |
| Configurable Range | **0.03 G – 0.30 G** (step `0.01 G`) | Lower values detect lighter strokes; higher values reject wave/handling noise |
| Zero-Cross Hysteresis | threshold × 15% | Prevents false triggers and chatter near the zero line |
| Trough Timeout | **4.0 s** | Exits `InTrough` to `Idle` if zero-crossing does not occur within threshold |
| Inactivity Timeout | **6.5 s** | Resets `spm` to `0` and `strokePhase` to `Idle` when rowing stops |

---

## 5. SPM Calculation
### Catch Timestamp — Sub-Sample Precision
The catch is registered at the **timestamp of the trough minimum** (the most negative point), not the zero-crossing. This provides more accurate timing by anchoring directly to the physical event.

### Dynamic Debounce
To prevent double-counting within a single stroke, a minimum inter-catch interval is enforced:

- **First stroke (`spm == 0`)**: Fixed debounce of **0.6 s**
- **Subsequent strokes (`spm > 0`)**: Adapts dynamically to the current SPM:

```
strokePeriod = 60.0 / currentSPM
debounce = clamp(strokePeriod × 0.45, min: 0.4 s, max: 2.0 s)
```

This allows the algorithm to accurately track high stroke rates (e.g., race start at 40+ SPM) without false rejections. Catch timestamps older than **30 s** are pruned from the buffer.

### Median of Recent Intervals
SPM is computed from the **median of up to the 3 most recent inter-catch intervals** (from the last 4 catch timestamps). The median is chosen over the mean because it is robust to outlier intervals caused by missed or false catches.

```
intervals = [t1→t2, t2→t3, t3→t4]    (from last 4 catch timestamps)
medianInterval = median(intervals)
rawSPM = 60.0 / medianInterval
```

Valid interval range: **0.5 s – 6.0 s** (equivalent to 10–120 SPM)

### Exponential Moving Average (EMA) Smoothing
On the first valid SPM calculation (`spm == 0`), `rawSPM` is rounded and published immediately without lag. For subsequent updates, EMA smoothing prevents display flickering while preserving fast response:

```
smoothedSPM = 0.6 × rawSPM + 0.4 × previousSPM
```

The weight of 0.6 on the current value ensures fast response to genuine rate changes while dampening noise.

---

## 6. System Summary

```
CMDeviceMotion (50 Hz, userAcceleration)
        │
        ▼
  Per-Axis 2nd-Order Butterworth LPF
  (fc = 3 Hz on X, Y, Z independently)
        │
        ▼
  Dynamic Axis Selection
  (EMA α = 0.02 on filtered amplitude + 5% hysteresis)
        │
        ▼
  Polarity Auto-Detection
  (3 consecutive samples > threshold, 2-stroke lock)
        │
        ▼
  3-State Finite State Machine
  (Idle → InTrough → InDrive, configurable 0.03–0.30 G threshold)
        │
        ▼
  Catch Event (at trough minimum)
        │
        ▼
  Dynamic Debounce Filter (0.6 s initial, clamp(period × 0.45, 0.4–2.0 s))
        │
        ▼
  Median of Last 3 Intervals → EMA Smoothing
        │
        ▼
  Published SPM (Int, rounded; 6.5 s inactivity reset → 0)
```

---

## 7. Privacy & Hardware Requirements
| Item | Detail |
|---|---|
| Hardware Required | iPhone accelerometer (built-in) |
| External Sensor | Not required |
| Location | Not required |
| Network | Not required |
| Data Transmission | All processing is strictly on-device; no sensor data leaves the device |

---

<hr>Version: 1.2<br>
Author: Kaito Nakahira / Antigravity AI<br>
Date: 2026-12-02
