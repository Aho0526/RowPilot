# RowPilot PM5 Communication Architecture v4.1
### Overview
In v4.1, we have updated and refined the communication specification to match the actual implementation. The traditional communication method that relied on “fixed-time waiting” remains eliminated in favor of a “State-Synchronized Architecture” that proceeds while monitoring the actual state (Machine Status) of the PM5.
Each PM5 is managed as an independent state machine, and the architecture is designed so that a delay or communication error in a single unit does not halt the entire system. This revision also explicitly documents ATT MTU handling, connection scalability limits, recovery boundaries, iOS lifecycle constraints, firmware behavior during `TERMINATE`, and telemetry deduplication rules.

## 1. Communication Layer
### Extended CSAFE Frame
Prioritizing stability when multiple PM5s are connected, all communication in Manager Mode (`PM5ManagerViewModel`) is standardized to the Extended CSAFE Frame.

### Structure: F0 [Destination] [Source] [Payload] [Checksum] F2
- **Destination Address**: `0xFD` (Default secondary address)
- **Source Address**: `0x00` (Host)
- **Checksum**: XOR of payload (Frame Contents) bytes only (does not include Destination/Source addresses).
- **Byte Stuffing**: Applied to the entire packet between the `0xF0` start flag and `0xF2` stop flag. This includes the `Destination`, `Source`, `Payload`, and `Checksum`.
- **Stuffed control bytes**: `0xF0` ~ `0xF3` (escaped using standard CSAFE stuffing method: prefixing `0xF3` and applying offset/XOR).

### ATT MTU & Fragmentation Policy
- **Transmit (`0x0021` Control Point)**: Manager Mode writes complete Extended CSAFE frames directly via `CBPeripheral.writeValue(_:for:type:.withResponse)` without manual 20-byte chunking, delegating packet segmentation to CoreBluetooth ATT MTU negotiation. (By contrast, single-erg Practice Mode in `RowErgManager` manually splits frames into 20-byte BLE chunks via a FIFO queue.)
- **Receive (`0x0022` Data Point)**: The parser (`parseManagerDataPoint`) unstuffs `0xF3` escape sequences within each single BLE Notification and extracts the Status Byte from Extended (`0xF0`), Standard (`0xF1`), or raw frames. Because Phase 2 only queries `GETSTATUS` (`0x80`), whose response fits in a single notification, **multi-notification chunk reassembly on `0x0022` is not implemented** and is outside the current Phase 2 protocol scope.
- **Builder Buffer Constraint**: Multi-frame splitting in Variable Interval mode (max 2 intervals per frame) primarily addresses PM5 firmware input buffer limits (single frames with 5+ intervals silently fail on PM5) rather than ATT MTU limits alone.

---

## 2. Transmission Architecture
### CSAFECommandQueue
To prevent instability in BLE communication, all transmissions are managed by a dedicated queue (using Swift Actors to guarantee order per device).

### Global Write Limiter
To prevent congestion in the CoreBluetooth internal queue, the number of concurrent BLE writes is limited globally.
- `maxConcurrentWrites = 3`

### Connection Scalability & Sample Rate Control
- **Enforced Connection Limits**: `SubscriptionPlan.maxPM5Connections` enforces per-plan concurrent PM5 limits at `addDevice(_:)` (`Free`: 1 unit, `Pro`: 4 units, `Manager` / `Team` / `MAX`: **10 units**; overridable in Developer Mode).
- **Sample Rate (`0x0034`)**: Configured upon characteristic discovery and via `updateRetrievalSpeed(_:)` (`1 Hz` → `0` / 1s, `2 Hz` → `1` / 500ms default, `3–4 Hz` → `2` / 250ms).
- **Limitation (No Dynamic Throttling)**: Automatic sample-rate throttling based on connected peripheral count is **not currently implemented**. When connecting near the 10-device ceiling, coaches can manually lower the retrieval speed to `1 Hz` (`1s`) in settings, while Phase 3 command writes remain bounded by `maxConcurrentWrites = 3`.

### Write Timeout
Individual write operations have a dedicated timeout duration:
- `writeTimeout = 2.0s`
If a write does not complete within this window, the operation fails and the device state is updated. Pending asynchronous continuations in the queue are guaranteed to be resumed with an error (`BLETimeoutError`) under lock to prevent queue stalls.

### Characteristic Demux (UUID Filtering)
CoreBluetooth invokes `peripheral(_:didWriteValueFor:error:)` for all `.withResponse` write operations. RowPilot strictly verifies that `characteristic.uuid == C2_CHAR_CONTROL_POINT` (`0x0021`) before completing CSAFE command promises, preventing Rowing Status Sample Rate (`0x0034`) write completions from prematurely unlocking the command queue.

---

### Inter-frame Delay
To comply with the CSAFE specification and ensure processing time on the PM5:
- **Minimum Inter-frame Gap**: `50ms` (standard gap inserted after each frame transmission).
- **Multi-frame Transmission Delay**: `150ms` (additional gap inserted between configuration chunks, e.g., during Variable Interval setup).

---

### Parallel / Sequential Hybrid
#### Within the Device
Sequential: Guarantees the transmission order to each PM5.

#### Between Devices
Parallel: Controls multiple PM5s in parallel.

---

## 3. v4.1 Workflow
### Phase 1 — TERMINATE
Send an unconditional forced reset to all PM5s at the start of the workflow.
- **CSAFE command**: `CSAFE_PM_SET_SCREENSTATE` (`0x76 0x04 0x13 0x02 0x01 0x02`) with ScreenType = `WORKOUT` (`0x01`) and ScreenValue = `TERMINATE` (`0x02`).
- **Pre-Check & Firmware Behavior**: RowPilot does not query the PM5's current Operational State before sending `TERMINATE`, and `parseManagerDataPoint` inspects only `Machine State` (bits 3–0) and `Busy Flag` (bit 5) rather than CSAFE `Prev Frame Status` bits (e.g., `PREV_REJECT`). If a PM5 is already on the Main Menu, `TERMINATE` may produce `PREV_REJECT` at the CSAFE layer while still succeeding at the BLE GATT `.withResponse` layer; Phase 2 then verifies actual convergence to `Ready` across firmware variations.
- **Purpose**:
  - End the current workout
  - Initialize PM5 internal state
  - Start state synchronization

---

### Phase 2 — Machine Status Polling
After TERMINATE, monitor PM5 status via 4Hz polling (`GETSTATUS` `0x80`).

#### Polling Target
Machine Status = Ready

#### Timeout
- `baseTimeout = 9.0s`
- `hardDeadline = 20.0s` (absolute cap preventing infinite polling if transitions loop)

#### Dynamic Extension
If any of the following conditions are met:
- PM5 returns Busy (Status Byte Bit 5 is set)
- PM5 is in: `InUse` / `Finish` / `Pause` status
- State transition is detected (Machine Status changes)
##### → Automatically extend the polling deadline (reset deadline to `9.0s` on state changes, or extend by `2.0s` during busy/transitional states, up to the `20.0s` hard deadline).

### Purpose
Safely accommodate:
- Save operations
- Workout termination processing
- State transition delays across PM5 firmware versions

---

### Phase 3 — CONFIG
After Ready synchronization is complete, individually send workout settings.
- **Opcode 0x01**: Set Workout Type (Fixed Distance/Time/Calorie, Interval, or Variable Interval)
- **Opcode 0x03**: Set Workout Duration
- **Opcode 0x04**: Set Rest Duration (Interval / Variable Interval workouts)
- **Opcode 0x05**: Set Split Duration (Fixed Distance/Time/Calorie workouts)
- **Opcode 0x06**: Set Target Pace Time (Variable Interval workouts)
- **Opcode 0x14**: Configure Workout
- **Opcode 0x13**: Set Screen State (Workout / Prepare to Row)

For Multi-frame Configuration (e.g. Variable Interval), frames are split to avoid builder limits (max 2 intervals per frame), transmitted sequentially with a `150ms` delay between them.

---

## 4. Fault Tolerance & Lifecycle Boundaries
### Healthy / Degraded Separation
Only when communication stops (e.g., 2.0s write timeout) or the state stagnates past Phase 2 deadlines:
- Transition to `Degraded`.

### Isolation Design
In the event of a failure on a single unit:
- Queue stop, workflow stop, and UI stop shall not occur.
- **Degraded Device handling**: In `CSAFECommandQueue`, settings/control commands other than `POLL_STATUS` and `TERMINATE*` are automatically skipped to prevent the queue from stalling. The device is marked as `.degraded` in the UI while other connected devices continue normally.

### Recovery Protocol (Queue vs. Workflow Layer)
- **Queue-Level Recovery**: If an allowed `POLL_STATUS` or `TERMINATE*` write succeeds on a degraded peripheral, `CSAFECommandQueue` automatically restores that peripheral's queue state to `.healthy`.
- **Workflow-Level Recovery (Manual Retry)**: Once `PM5DeviceMetrics.configStatus` becomes `.degraded("Failed at ...")`, RowPilot **does not automatically re-run Phase 1–3 in the background**. Instead, the dashboard card displays a warning and a **Retry** button, allowing the coach to re-trigger `retryWorkflow(for:)` for that specific device only.
- **BLE Disconnection Recovery**: On unexpected `didDisconnectPeripheral` (when not in `ignoredDeviceIDs`), `commandQueue.removeDevice(for:)` clears pending continuations and degraded state, and `centralManager.connect` initiates automatic reconnection and service/notification re-discovery.
- **No Cross-Boat Start-Time Compensation**: If other boats have already begun rowing while a unit recovers, RowPilot does not offset or synchronize elapsed time across boats; each PM5 tracks its workout locally upon flywheel start.

### Exponential Backoff Retry
When sending Phase 1 (`TERMINATE`) or Phase 3 (`CONFIG`) packets, if a write fails, it is retried up to 2 times with exponential backoff:
- **1st retry delay**: `100ms`
- **2nd retry delay**: `200ms`

### iOS App Lifecycle & Known Limitations
- **Background Modes & State Restoration**: `RowPilot-Info.plist` enables `location` and `remote-notification` background modes, but **does not declare `bluetooth-central`**. `CBCentralManager` is initialized without `CBCentralManagerOptionRestoreIdentifierKey`, so CoreBluetooth State Restoration (`willRestoreState`) is **not implemented**.
- **Bluetooth Power Cycling**: `centralManagerDidUpdateState(_:)` updates `isBluetoothPoweredOn` only and **does not automatically reconstruct sessions or re-subscribe characteristics** after a Bluetooth radio toggle or OS suspension. Reconnection from the UI is required after Bluetooth power loss.

---

## 5. Data Acquisition
### Subscribed Characteristics
- **General Status (`0x0031`)**: Distance, Elapsed Time, Interval Type (byte 7), Workout State (byte 8), Rowing State (byte 9)
- **Rowing Status (`0x0032`)**: Stroke Rate (SPM), Pace /500m, Heart Rate (byte 6)
- **Power Data (`0x0033`)**: Average Power (Watts, bytes 4–5), Total Calories (bytes 6–7)
- **Stroke Data (`0x0035`)**: Raw stroke data bytes (debug inspection)
- **Additional Stroke Data (`0x0036`)**: Instantaneous Watts (Power)
- **Data Point (`0x0022`)**: CSAFE responses, Machine Status (Status Byte Bits 3–0), Busy Flag (Status Byte Bit 5)
- **BLE Heart Rate (`0x180D` / `0x2A37`)**: Live Heart Rate when a heart rate service is exposed

*(Note: `0x0037` End of Workout is included in service discovery but is not subscribed for notifications.)*

### Deduplication, Stale-Data Guards & Packet Loss Policy
Concept2 BLE notifications (`0x0031`–`0x0036`) carry instantaneous state snapshots without protocol sequence numbers or timestamps. RowPilot mitigates distortion through application-level guards:
- **Transition Isolation**: While `configStatus` is `.resetting`, `.polling`, or `.configuring`, incoming `0x0031` updates are ignored to prevent prior-workout values from contaminating newly initialized metrics.
- **Time/Distance Monotonicity Deduplication**: The 0.5s `recordDataPoints()` sampler appends a `WorkoutDataPoint` only when `elapsedTime > lastRecordedTimeOffset || distance > lastRecordedDistance`, preventing duplicate notifications or stationary states from inflating sample counts.
- **Inactivity / Rest Zeroing**: `strokeRate` and `power` are reset to `0` during inactive/rest workout states (`0, 2, 3, 6–13`), `pause`/`finish` states, or if more than `5.0s` pass without active stroke updates (`lastActiveStrokeAt`).
- **No Gap Interpolation**: Missing BLE notification packets are not interpolated; instead, session summaries anchor to cumulative hardware totals wherever available.

### Workout Summary Metrics Calculation
When saving workout sessions, true session-wide averages are persisted:
- **Average Pace /500m**: Calculated from total distance and total elapsed time `(elapsedTime / distance) * 500.0` (with fallback to valid data point paces).
- **Average Stroke Rate (SPM)**: Filtered mean of valid active rowing samples (`spm > 0`) recorded in `workoutDataPoints`.
- **Average Power (Watts)**: Taken from hardware register `0x33` bytes 4–5 (with fallback to the arithmetic mean of positive power data points).

---

## 6. UI / UX Philosophy
v4.1 maintains an optimistic UI.
The dashboard loads immediately after a button is pressed, while status synchronization for each PM5 proceeds in the background.

### Goals
- Improve operational responsiveness
- Eliminate the feeling of waiting for communication
- Individual visualization of faulty devices

---

## 7. Design Philosophy
v4.1 is a “Stable Base Architecture” intended for actual operation and release on the App Store.
The objective is:
not to be theoretically the strongest,
but to prioritize reliability in real-world BLE environments above all else.

<hr>Version: 4.1<br>
Author: Kaito Nakahira / Antigravity AI<br>
Date: 2026-11-24
