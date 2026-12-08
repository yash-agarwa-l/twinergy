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
Only `device_id`, `entries`, `exits`, `sensor_ready` and `baseline_ready` are required. Same reply. Optional: `rssi`, `firmware`.

### Counter poller
`COUNTER_POLL=Twinergy_Counter_01@http://192.168.1.50,...` polls `GET <url>/data` every 1 s (backoff up to 30 s on failure) and feeds the same ingest path.

An unknown `device_id` is registered with no room and shows up as "New".

## Shared types

```ts
type RoomState = 'occupied' | 'likely_occupied' | 'vacant' | 'likely_vacant' | 'unknown'
type Freshness = 'live' | 'stale' | 'offline'          // <15 s, <60 s, otherwise (from thresholds)
type Co2Band   = 'good' | 'elevated' | 'high'          // <800, 800..1200, >1200 (from thresholds)
type Trend     = 'rising' | 'steady' | 'falling'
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
    entriesToday: number
    exitsToday: number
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
| `GET /api/rooms` | | `{serverTime, summary: {occupied, vacant, activeAlerts, devicesOffline}, rooms: RoomSnapshot[]}` |
| `POST /api/rooms` **admin** | `{hostel, floor, name, capacity}` | `201 RoomSnapshot` |
| `GET /api/rooms/:id/live` | | `{serverTime, room: RoomSnapshot}` |
| `GET /api/rooms/:id/history?from&to&step` | | `History` |
| `GET /api/rooms/:id/daily?from&to` | | `{days: DailySummary[]}` oldest first |
| `GET /api/rooms/:id/heatmap?from&to` | | `{cells: (number \| null)[][]}` 7 rows (Mon..Sun) x 24 IST hours, average count |
| `GET /api/rooms/:id/events?from&to&limit` | | `{events: RoomEvent[]}` newest first, limit 100 |
| `PUT /api/rooms/:id/thresholds` **admin** | `Partial<Thresholds> & {capacity?}` | `RoomSnapshot` |
| `POST /api/rooms/:id/reset-count` **admin** | `{by}` | `RoomSnapshot` |
| `GET /api/devices` | | `{serverTime, devices: Device[]}` |
| `PUT /api/devices/:deviceId` **admin** | `{roomId: string \| null}` | `Device`; 409 if the room already has that type |
| `GET /api/alerts?status=active\|past\|all` | | `{alerts: Alert[]}` newest first, at most 200 |
| `POST /api/alerts/:id/ack` | `{by}` | `Alert` |
| `GET /api/export.csv?room&from&to` | | CSV of readings and events, timestamps in IST |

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
At most 500 points. Every step in the range has a point; a step without data has `null` values, so charts draw gaps. `step` is optional and only ever raised to keep the limit.

## `WS /api/live`

Client sends `{"type":"subscribe","rooms":"all"}` or `{"type":"subscribe","rooms":["<id>"]}`; a later message replaces the earlier one.

Server sends:
- `{"type":"room","serverTime":"...","room":RoomSnapshot}` for each subscribed room on subscribe, on each change and at least every 5 s
- `{"type":"alerts"}` when any alert opens, closes or is acknowledged: refetch the list
- `{"type":"event","event":RoomEvent}` for subscribed rooms

The app falls back to polling every 5 s while the socket is down.
