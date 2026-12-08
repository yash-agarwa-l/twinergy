# API contract

The backend and the app are both built against this file. Change it first, then the code.

- App-facing JSON is camelCase. Device-facing JSON keeps the firmware's snake_case.
- Instants are ISO 8601 UTC strings (`2026-12-08T09:30:00.000Z`). "Today" and calendar days are IST.
- Errors: `{"error": {"code": "room_not_found", "message": "Room not found"}}` with 400, 401, 404 or 409.
- If `ADMIN_KEY` is set, endpoints marked **admin** need the header `x-admin-key`. If `DEVICE_API_KEY` is set, device endpoints need `x-device-key`. Both are off when unset (lab use).

## Device endpoints

### `POST /api/sensor-data`
```json
{"device_id":"Twinergy_ESP32_01","sensor":"SCD40","co2_ppm":850,"temperature_c":23.5,
 "relative_humidity_pct":45.2,"timestamp":"2026-12-08T15:00:00+0530","uptime_ms":123456}
```
`timestamp` may be `time_not_synchronized`, and its offset may be `+0530` or `+05:30`. Optional: `rssi`, `firmware`. Replies `200 {"ok":true}`.

### `POST /api/counter-data`
```json
{"device_id":"Twinergy_Counter_01","entries":12,"exits":9,"occupancy":3,"capacity":100,
 "sensor_ready":true,"baseline_ready":true,"uptime_ms":123456,"restart_number":4}
```
Required: `device_id`, `entries`, `exits`, `sensor_ready`, `baseline_ready`, `uptime_ms`. Optional: `restart_number`, `rssi`, `firmware`. Same reply. `occupancy` and `capacity` are accepted and ignored: `occupancy` is clamped at 0 on the device, which hides drift, and capacity belongs to the room.

**Restart detection (push).** With boot time = `received_at - uptime_ms`, the counter restarted if any of these holds:
1. `restart_number` changed.
2. `uptime_ms` went down, unless it is the 32-bit `millis()` wrap (about 49.7 days): previous uptime + elapsed time - 2^32 is within 10 s of the new uptime.
3. `restart_number` is absent and the boot time moved later by more than 10 s. This catches a restart during a long outage, after which uptime can already be higher than before.

After a restart the new `entries` and `exits` are the delta; otherwise the difference is. A drop in the counts is not used as a signal here.

### Counter poller
`COUNTER_POLL=Twinergy_Counter_01@http://192.168.1.50,...` polls `GET <url>/data` every 1 s (backoff up to 30 s on failure) and feeds the same ingest path. `/data` has no uptime, so here a restart is a drop in `entries` or `exits`. That misses a restart when the counts have already passed their old values by the next reading, so these devices report `restartDetection: "weak"`, and duplicate detection does not apply to them.

### Unknown devices
An unknown `device_id` is registered with no room and shows up as "New". At most 20 devices can be unassigned; past that, new IDs get `403 too_many_unassigned`. Known devices are never affected. A device that was never assigned and has been silent for 24 h is removed, so junk IDs cannot block a real install for good.

### Moving a device
Every reading, snapshot and event stores the `room_id` at the time it arrived, and all room data (history, slope, empty level, today's totals, CSV) is selected by that. Moving a device never moves its past. When a counter is assigned to a room, that room's count starts at 0.

### Duplicate IDs
Two boot times interleaving under one ID mean two boards share it. The newcomer gets `409 duplicate_device`, the count goes back to what it was before the newcomer, and a `duplicate_device` alert opens. If the first board stays silent past the offline limit, the other one is accepted as its replacement. An ID already registered as the other type gets `409 device_type_mismatch`.

## Shared types

```ts
type RoomState = 'occupied' | 'likely_occupied' | 'vacant' | 'likely_vacant' | 'unknown'
type Freshness = 'live' | 'stale' | 'offline'          // <15 s, <60 s, otherwise (from thresholds)
type Co2Band   = 'good' | 'elevated' | 'high'          // <800, 800..1200, >1200 (from thresholds)
type Trend     = 'rising' | 'steady' | 'falling'      // slope >= +co2RisePpmPer5Min, between, <= -co2RisePpmPer5Min
type DeviceType = 'air' | 'counter'
type DeviceStatus = 'online' | 'stale' | 'offline' | 'faulty'   // faulty = sending, but sensor_ready is false
type AlertType = 'co2_high' | 'device_offline' | 'counter_uncalibrated' | 'count_drift'
               | 'over_capacity' | 'sensor_fault' | 'duplicate_device'
type EventType = 'entry' | 'exit' | 'counter_restart' | 'calibrated' | 'count_reset'
               | 'device_offline' | 'device_online' | 'alert_raised'

interface Thresholds {
  co2ElevatedPpm: number      // 800
  co2HighPpm: number          // 1200
  staleAfterSec: number       // 15
  offlineAfterSec: number     // 60
  vacancyTimeoutMin: number   // 10
  co2RisePpmPer5Min: number   // 30, also the limit for "falling"
  driftMarginPpm: number      // 100, above the empty level
  driftWindowMin: number      // 30
}

interface Device {
  deviceId: string
  type: DeviceType
  roomId: string | null
  roomName: string | null
  status: DeviceStatus
  lastSeen: string | null
  uptimeMs: number | null
  restarts24h: number
  timeSynced: boolean | null      // air only
  sensorReady: boolean | null     // counter only
  baselineReady: boolean | null   // counter only
  calibrationSuspect: boolean     // baseline captured while CO2 was rising
  firmware: string | null
  rssi: number | null
  restartDetection: 'reliable' | 'weak' | null   // counter only; weak = polled, no uptime
}

interface DeviceDetail extends Device {
  lastPayload: object | null
}

interface RoomSnapshot {
  id: string
  hostel: string
  floor: number
  name: string
  capacity: number
  state: RoomState
  stateSince: string
  stateReason: string             // one short sentence for people, e.g. "CO2 is rising although the door count is 0"
  occupancy: null | {             // null = no counter fitted
    count: number                 // max(0, rawCount)
    rawCount: number
    entriesToday: number          // since IST midnight, summed across counter restarts,
    exitsToday: number            // not changed by a count reset
    drifted: boolean
    freshness: Freshness
    updatedAt: string
  }
  air: null | {                   // null = no air node fitted
    co2Ppm: number
    temperatureC: number
    humidityPct: number
    co2Band: Co2Band
    co2Trend: Trend
    co2Slope: number              // ppm per 5 min, fitted line
    emptyLevelPpm: number | null  // 5th percentile of the last 24 h; null under 6 h of data, and rule 5 is then skipped
    highSince: string | null      // start of the current continuous run above co2HighPpm
    outOfRange: boolean           // outside 400..5000 ppm
    freshness: Freshness
    updatedAt: string
  }
  activeAlerts: number
  devices: Device[]
  thresholds: Thresholds
}

interface RoomEvent { id: number; roomId: string; at: string; type: EventType; detail: string }

interface Alert {
  id: number
  roomId: string | null
  roomName: string | null
  deviceId: string | null
  type: AlertType
  message: string
  startedAt: string
  endedAt: string | null          // null = active
  acknowledgedBy: string | null
  acknowledgedAt: string | null
}
```

A fitted device that has never sent anything gives `null` for its panel; the app uses `devices` to tell "No sensor fitted" from "Waiting for first reading".

## App endpoints

| Endpoint | Body | Returns |
| --- | --- | --- |
| `GET /api/health` | | `{ok, serverTime}` |
| `GET /api/rooms` | | `{serverTime, summary: {occupied, vacant, unconfirmed, activeAlerts, devicesOffline}, rooms: RoomSnapshot[]}` |
| `POST /api/rooms` **admin** | `{hostel, floor, name, capacity}` | `201 RoomSnapshot` |
| `GET /api/rooms/:id/live` | | `{serverTime, room: RoomSnapshot}` |
| `GET /api/rooms/:id/history?from&to&step` | | `History` |
| `GET /api/rooms/:id/daily?from&to` | | `{days: DailySummary[]}` oldest first |
| `GET /api/rooms/:id/heatmap?from&to` | | `{cells: (number \| null)[][]}` 7 rows (Mon..Sun) x 24 IST hours, average count |
| `GET /api/rooms/:id/events?from&to&limit&before` | | `{events: RoomEvent[], nextBefore: number \| null}` newest first by id, limit 100; pass `nextBefore` as `before` for the next page |
| `PUT /api/rooms/:id/thresholds` **admin** | `Partial<Thresholds> & {capacity?}` | `RoomSnapshot` |
| `POST /api/rooms/:id/reset-count` **admin** | `{by}` | `RoomSnapshot` |
| `GET /api/devices` | | `{serverTime, devices: Device[]}` |
| `GET /api/devices/:deviceId` | | `DeviceDetail`, the only call with `lastPayload` |
| `PUT /api/devices/:deviceId` **admin** | `{roomId: string \| null}` | `Device`; 409 if the room already has that type |
| `GET /api/alerts?status=active\|past\|all` | | `{alerts: Alert[]}` newest first, at most 200 |
| `POST /api/alerts/:id/ack` | `{by}` | `Alert` |
| `GET /api/export.csv?room&from&to` | | CSV of readings and events, timestamps in IST |

Summary groups: `occupied` = occupied + likely_occupied; `vacant` = vacant only, because it is what power cut-offs would rely on; `unconfirmed` = likely_vacant + unknown. The three add up to all rooms, and the app's filters use the same groups.

Reset count stores the total raw count (entries - exits, summed across restarts) at the moment of the reset as the offset. `rawCount` = total raw count - offset, so it stays right when the counter restarts later.

```ts
interface History {
  from: string; to: string; stepSeconds: number
  points: {t: string; co2: number|null; temperature: number|null; humidity: number|null; count: number|null}[]
  events: RoomEvent[]   // entry and exit only, empty for ranges over 24 h
}
interface DailySummary {
  date: string          // IST, YYYY-MM-DD
  peakCount: number | null; hoursOccupied: number; hoursVacant: number
  avgCo2: number | null; peakCo2: number | null; minutesHighCo2: number
}
```
`count` is the maximum within the step and `co2`, `temperature` and `humidity` are averages. Only the heatmap averages the count.

At most 500 points. Every step in the range has a point; a step without data has `null` values, so charts draw gaps. `step` is optional and only ever raised to keep the limit.

## `WS /api/live`

Client sends `{"type":"subscribe","rooms":"all"}` or `{"type":"subscribe","rooms":["<id>"]}`; a later message replaces the earlier one.

Server sends:
- `{"type":"room","serverTime":"...","room":RoomSnapshot}` for each subscribed room: on subscribe, at once on a new air reading or when the count, state, alerts or a device status changes, and otherwise at most every 5 s for a counter message that changed nothing
- `{"type":"alerts"}` when any alert opens, closes or is acknowledged: refetch the list
- `{"type":"event","event":RoomEvent}` for subscribed rooms
- `{"type":"ping"}` every 10 s, whatever the subscription

The socket uses permessage-deflate. The app reconnects after 15 s without any message, and polls every 5 s while the socket is down.
