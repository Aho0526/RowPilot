# RowPilot PM5 BLE Connection Overview

### Overview
RowPilot connects to Concept2 PM5 performance monitors via Bluetooth Low Energy (BLE) using the CSAFE (Communication Standard for Fitness Equipment) protocol.
This document describes the connection model, supported features, and data acquisition strategy at a level suitable for open reference.

---

## 1. BLE Connection Model
### Multi-Device Support
RowPilot is designed for multi-boat environments such as crew training sessions.
Multiple PM5 monitors can be connected and controlled simultaneously, with each unit managed as an independent state machine.

- **Max Connections**: Enforced per subscription plan (`Free`: 1, `Pro`: 4, `Manager` / `Team` / `MAX`: up to 10 peripherals), subject to iOS CoreBluetooth stability constraints
- **Parallelism**: Commands to separate PM5 units are dispatched in parallel
- **Isolation**: A failure or delay on one unit does not halt communication with others

### Connection Flow
```
Scan → Discover PM5 → Connect → Discover Services → Discover Characteristics → Subscribe Notifications → Ready
```

#### CSAFE Service UUID
```
CE060030-43E5-11E4-916C-0800200C9A66
```

#### Key Characteristics
| Characteristic | Direction | Purpose |
|---|---|---|
| TX (Write) | App → PM5 | Send CSAFE commands |
| RX (Notify) | PM5 → App | Receive CSAFE responses |

---

## 2. CSAFE Protocol
### Frame Format
RowPilot builds Standard CSAFE frames (`0xF1 ... 0xF2`) in Practice Mode and Extended CSAFE frames (`0xF0 [Dest] [Src] ... 0xF2`) in multi-device Manager Mode, with XOR checksums and byte stuffing.

```
Standard: F1 [Stuffed(Payload + Checksum)] F2
Extended: F0 [Stuffed(Dest + Src + Payload + Checksum)] F2
```

### Byte Stuffing
Control bytes `0xF0`, `0xF1`, `0xF2`, and `0xF3` within the payload or checksum are byte-stuffed as `0xF3, (byte & 0x03)` on transmit and unstuffed on receive in accordance with the Concept2 PM5 CSAFE specification.

### ATT MTU Handling
- **Manager Mode (`PM5ManagerViewModel`)**: Transmits full CSAFE frames over BLE ATT MTU without manual 20-byte chunking, letting iOS CoreBluetooth negotiate packet segmentation cleanly.
- **Practice Mode (`RowErgManager`)**: Serializes chunked writes via a sequential FIFO queue (`pendingCSAFEQueue`) with inter-chunk spacing.

---

## 3. Key Data Streams
RowPilot subscribes to Concept2 notifications (and optionally pairs a standard BLE Heart Rate sensor `0x180D`/`0x2A37`) during active sessions.

| Stream / Characteristic | Data Acquired |
|---|---|
| `0x0031` General Status | Elapsed Time, Distance (m), Workout State, Interval Type |
| `0x0032` Additional Status 1 | Stroke Rate (SPM), Pace (/500m), Heart Rate (`1..<255` valid; `255` invalid/absent ignored) |
| `0x0033` Additional Status 2 | Interval / Average Power (Watts), Total Calories |
| `0x0035` Stroke Data | Projected Distance/Time, Stroke Count (debug inspection in Manager Mode) |
| `0x0036` Additional Stroke Data | Instantaneous Power (Watts) |
| `0x180D / 0x2A37` BLE Heart Rate | Live Heart Rate (directly from PM5 HRS or dedicated iPhone-paired chest/arm strap via `HeartRateSensorManager`) |
| `0x0022` CSAFE Data Point | Machine Status (`0x80`–`0x8F`), CSAFE response status & unstuffed frames |

### Polling / Sampling Interval
PM5 sample rates can be configured via `0x0034` (`1 Hz`, `2 Hz`, or `4 Hz`), and workout timeline data points (`WorkoutDataPoint`) are recorded at 1 Hz alongside optional heart rate values.

---

## 4. Workout Programming
### Supported Workout Types
RowPilot supports programming workouts directly to the PM5 from the app.

| Workout Type | CSAFE Code |
|---|---|
| Fixed Time | `0x01` |
| Fixed Distance | `0x02` |
| Variable Intervals | `0x08` |

### Variable Interval Strategy
Variable Interval workouts (multiple work/rest segments with different distances or times) require a multi-frame transaction due to PM5 firmware buffer constraints.
Each interval is sent in its own CSAFE frame sequentially, followed by a finalization command.
See [Variable Interval Communication Architecture](./Variable%20Interval%20Communication%20Architecture.md) for full protocol details.

---

## 5. Machine Status Synchronization
Before programming a new workout, RowPilot ensures all connected PM5 units are in a `Ready` state.

### Synchronization Phases
1. **TERMINATE** — Send a reset to all PM5s to end any ongoing workout and clear internal state
2. **Status Polling** — Monitor Machine Status at 4 Hz until all units report `Ready`
3. **CONFIG** — Transmit workout parameters (distance, time, split, screen state) to each unit

### Timeout & Resilience
- Base timeout: **9.0 seconds**
- The timeout is dynamically extended if transitional states (`Busy`, `InUse`, `Finish`) are detected, accommodating PM5-side save operations and state transitions.

For full details on the state-synchronized architecture, see [PM5 Communication Architecture v4.1](./PM5%20Communication%20Architecture%20v4.1.md).

---

## 6. Transmission Safeguards
To ensure stability in real-world BLE environments:

| Safeguard | Value | Purpose |
|---|---|---|
| Inter-Frame Gap | 50 ms | Compliance with CSAFE spec; prevents frame collisions |
| Max Concurrent Writes | 3 | Prevents CoreBluetooth internal queue congestion |
| Per-Device Queue | Sequential | Guarantees frame ordering per PM5 |

---

## 7. Design Philosophy
The PM5 communication stack in RowPilot is built for reliability in real-world environments, not theoretical throughput.

- **Optimistic UI**: The dashboard loads immediately after a button press; BLE synchronization proceeds in the background.
- **Fault Isolation**: No single PM5 failure causes a system-wide halt.
- **Production-Ready**: The architecture is designed for App Store release, prioritizing correctness and user experience over raw performance.

---

<hr>Version: 1.1<br>
Author: Kaito Nakahira / Antigravity AI<br>
Date: 2026-11-24
