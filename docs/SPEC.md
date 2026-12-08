# Twinergy Room Monitor: App Spec

Dec 8, 2026 · @Yash Agarwal

One Flutter app shows each room's air quality (SCD40: CO2, temperature, humidity) and its doorway people count (VL53L8CX) on one screen, so wardens and the administration can see whether a room is occupied and switch off lights and AC in empty rooms.

## Problem and goals

Today the two sensors live in separate worlds. The SCD40 board pushes readings to a server nobody can view, and the people counter serves its own web page that only works on the same Wi-Fi. Neither shows history, neither is linked to a room, and neither says when it has failed. Without a combined view, the administration cannot trust either signal enough to automate power cut-offs.

**Goals**

1. Show live occupancy, CO2, temperature and humidity for a room on one screen, no more than 6 seconds old on the local network (p95).
2. Combine both sensors into one room state (Occupied, Likely occupied, Vacant, Unknown) that is right in at least 90% of a 50-crossing controlled test.
3. Show every device's health (online, calibrated, time synced) so a failed sensor is noticed within 60 seconds.
4. Keep 30 days of history per room for daily patterns and energy-saving reports.
5. Give the administration a data trail to justify automatic lights/AC cut-off in phase 2.

## What the devices send today

The two boards talk in opposite directions: the SCD40 board pushes to a server, while the people counter waits to be asked. The app's backend must handle both.

|  | Air-quality node | Doorway counter node |
| --- | --- | --- |
| Sensor | Sensirion SCD40 (I2C 0x62) | ST VL53L8CX, 8x8 time-of-flight (I2C) |
| Direction | Push: HTTP POST to `/api/sensor-data` | Pull: ESP32 serves `GET /data` and a web page on port 80 |
| Cadence | Every 5 s | Counts update on each crossing; page polls every 1 s |
| Payload | `device_id`, `sensor`, `co2_ppm`, `temperature_c`, `relative_humidity_pct`, `timestamp`, `uptime_ms` | `entries`, `exits`, `occupancy`, `capacity`, `sensor_ready`, `baseline_ready` |
| Identity | `Twinergy_ESP32_01` | None in the payload |
| Time | IST from NTP, or `time_not_synchronized` before sync | None |
| Memory | None; readings during a Wi-Fi drop are lost | Counts live in RAM and reset to 0 on every restart |
| Extras | Startup blocks until Wi-Fi connects | Empty-doorway calibration at boot; OTA updates (second sketch) |

Limits found in the firmware that the app must respect:

- `occupancy` is clamped at 0, so a missed entry hides as a silent drift; the backend must compute raw `entries - exits` itself.
- The counter is an estimate: people walking shoulder to shoulder can merge into one blob and count once.
- `capacity` is fixed at 100, which suggests a hall or common-area doorway rather than a single hostel room.
- The timestamp offset is written as `+0530`, not `+05:30`, so a strict ISO 8601 parser will reject it.
- Wi-Fi and OTA passwords are hard-coded in the source, and neither endpoint has authentication.

## System architecture

The app never talks to a sensor directly: both devices feed one backend, which stores readings, works out each room's state and serves the app.

&#91;embedded content: system architecture · 2 devices, backend, app\]

In v1 the backend polls the counter, which only works while both are on the same network. Once the counter pushes its own data (a P0 firmware change), the poller goes away and devices can sit on any network with internet access.

## Users and user stories

Three roles use the app; the warden's live view is the core of v1.

| Role | Who | Needs most |
| --- | --- | --- |
| Warden | Hostel warden or caretaker on a floor | Which rooms are occupied now, and which need attention |
| Admin | Estate or electricity department staff | History, energy reports, device setup and thresholds |
| Installer | Student or technician fitting sensors | Pairing a device to a room and checking it works |

**Warden**

1. As a warden, I want to see every room on my floor with its occupancy and CO2 colour so that I can spot empty rooms with power on at a glance.
2. As a warden, I want a room's live count, entries and exits so that I can confirm the room is really empty before acting.
3. As a warden, I want an alert when CO2 stays above 1,200 ppm so that I can open windows or check ventilation.
4. As a warden, I want to see when a sensor is offline or uncalibrated so that I do not trust stale numbers.

**Admin**

5. As an admin, I want hourly occupancy and CO2 history per room so that I can see when rooms are empty and how much power could be saved.
6. As an admin, I want to set CO2 bands, capacity and offline timeouts per room or floor so that alerts fit each space.
7. As an admin, I want to export readings as CSV so that I can include them in reports to the institute.
8. As an admin, I want to reset a room's count when it has drifted so that occupancy matches reality.

**Installer**

9. As an installer, I want to assign a new device to a room by scanning or picking it from a list so that its data lands in the right place.
10. As an installer, I want a live check screen showing raw readings and calibration status so that I can verify mounting before leaving.

## App features and screens

The app has six screens; P0 is the smallest set that makes a working demo for one room with both sensors. P1 follows for multi-room use, and P2 is designed for but not built.

### 1. Room overview

| Feature | Priority | Acceptance criteria |
| --- | --- | --- |
| Room cards grouped by hostel and floor | P0 | Each card shows room name, room state chip, people count, CO2 value with colour band, and "updated Xs ago" |
| Colour bands for CO2 | P0 | Green below 800 ppm, amber 800 to 1,200, red above 1,200; bands editable by admin (P1) |
| Stale and offline marking | P0 | Card greys out after 15 s without data and shows "Offline" after 60 s; values are never shown as live when stale |
| Filters and sort | P1 | Filter by state (Vacant, Occupied, Alert, Offline); sort by CO2 or count |
| Summary strip | P1 | Totals at the top: rooms occupied, rooms vacant, active alerts, devices offline |

### 2. Room detail (live)

| Feature | Priority | Acceptance criteria |
| --- | --- | --- |
| Occupancy panel | P0 | Large current count, entries and exits today, room state, and an "estimate" label |
| Air panel | P0 | CO2 (ppm) with trend arrow (rising, steady, falling over 5 min), temperature (°C), humidity (%) |
| Live combined chart | P0 | Last 60 min: CO2 as a line, occupancy as a step line on a second axis, entry/exit marks on the time axis; gaps shown as gaps, never joined |
| Event log | P0 | Newest first: entry, exit, counter restart, calibration done, device offline/online, alert raised |
| Device strip | P0 | One chip per device in the room: online, calibrated, time synced, last seen |
| Ventilation hint | P1 | When CO2 is red for 10 min, show "Needs fresh air" with the minutes elapsed |
| Reset count | P1 | Admin-only, confirm dialog, logged with who and when; needs firmware support |

### 3. History and analytics

| Feature | Priority | Acceptance criteria |
| --- | --- | --- |
| Range picker | P0 | Today, 24 h, 7 days, 30 days, custom; chart rescales and downsamples to at most 500 points |
| Occupancy and CO2 history chart | P0 | Same layout as the live chart over the chosen range |
| Hour-by-day heatmap | P1 | 7 x 24 grid of average occupancy, showing when the room is usually empty |
| Daily summary | P1 | Per day: peak count, hours occupied, hours vacant, average and peak CO2, minutes above 1,200 ppm |
| CSV export | P1 | Exports the chosen range for one room or a floor, with timestamps in IST |
| Energy-saving estimate | P2 | Vacant hours multiplied by connected load, once lights/AC status is measured |

### 4. Alerts

| Feature | Priority | Acceptance criteria |
| --- | --- | --- |
| Alert list | P0 | Active and past alerts with room, type, start time and duration |
| Alert types | P0 | CO2 above threshold for 10 min, device offline 60 s, counter not calibrated, possible count drift, occupancy over capacity |
| Acknowledge | P1 | Warden can acknowledge; alert stays in history with who acknowledged it |
| Push notifications | P1 | Phone notification for new alerts, muted during quiet hours set by admin |

### 5. Device health

| Feature | Priority | Acceptance criteria |
| --- | --- | --- |
| Device list | P0 | Every device with type, room, status, last seen, uptime, restarts in the last 24 h |
| Device detail | P1 | Raw last payload, Wi-Fi signal, firmware version, calibration time, time-sync state |
| Installer check screen | P1 | Live raw values at 1 s refresh for the device being fitted, with pass/fail for calibration and data flow |

### 6. Admin and setup

| Feature | Priority | Acceptance criteria |
| --- | --- | --- |
| Device registry | P0 | Assign a device ID to a room; a device can belong to one room only; unassigned devices listed as "New" |
| Thresholds | P1 | CO2 bands, capacity, offline timeout, vacancy timeout per room, with floor-level defaults |
| Roles and login | P1 | Warden, Admin, Installer; wardens see only their floors |
| Recalibrate counter | P2 | Trigger baseline capture remotely, with a warning to clear the doorway |
| Lights and AC control | P2 | Show relay/IR status and allow manual override once actuators exist |

### Across all screens

- Pull to refresh, and live updates while a screen is open (P0).
- Light and dark themes; every colour band also carries a text label, never colour alone (P0).
- Units fixed to ppm, °C and %; times in IST (P0).
- Empty states: no rooms yet, no devices in this room, no data in this range (P0).

## Combined room state

The backend, not the app, decides each room's state: the door count gives a fast answer and the CO2 trend confirms or questions it. Rules run top to bottom every 5 s; the first match wins.

| Order | Condition | Room state | App shows |
| --- | --- | --- | --- |
| 1 | Both devices offline, or counter not calibrated and air node offline | Unknown | Grey chip, last known values marked stale |
| 2 | Raw count (entries minus exits) is 1 or more, and CO2 is not contradicting (rule 5) | Occupied | Count and green "Occupied" chip |
| 3 | Raw count is 0, but CO2 has risen at least 30 ppm over the last 5 min | Likely occupied | Amber chip: "Someone may be inside" |
| 4 | Raw count is 0, and CO2 has been steady or falling for the vacancy timeout (default 10 min) | Vacant | "Vacant for N min" |
| 5 | Raw count is 1 or more, but CO2 has been within 100 ppm of the room's empty level and falling for 30 min with no crossings | Likely vacant, count drifted | Amber chip plus a drift alert; admin can reset the count |
| 6 | Raw count below 0 | Treated as 0 | Drift alert, because an entry was missed |

How the inputs are computed:

- **Raw count** comes from the counter's `entries` and `exits`, added up across counter restarts (see edge cases), never from its clamped `occupancy`.
- **CO2 trend** is the slope of a straight line fitted to the last 5 min of readings (60 samples). A fitted slope ignores the SCD40's normal ±50 ppm jitter better than comparing two readings.
- **Empty level** is the room's typical CO2 when vacant, learned as the low end of the last 24 h of readings. Fresh outdoor air is about 420 ppm, so the learned level should sit near that.
- **Only one device in a room** still works: count-only rooms skip the CO2 checks, and CO2-only rooms use rules 3 and 4 with the slope alone.

All numbers above are starting values, editable per room by an admin, and should be tuned with real data from the pilot.

## Data model and API

Seven tables hold everything the screens need; raw readings are kept 30 days and one-minute summaries for a year. At 5 s per reading, one air node adds about 17,000 rows a day, so plain PostgreSQL (or TimescaleDB later) is enough.

| Table | Key fields | Notes |
| --- | --- | --- |
| rooms | id, hostel, floor, name, capacity, thresholds | Thresholds fall back to floor defaults |
| devices | device\_id, type (air or counter), room\_id, firmware, last\_seen, status | One room per device; unassigned devices have no room |
| air\_readings | device\_id, received\_at, device\_time, time\_synced, co2\_ppm, temperature\_c, humidity\_pct, uptime\_ms | `received_at` is the server clock and is used for charts |
| counter\_snapshots | device\_id, received\_at, entries, exits, sensor\_ready, baseline\_ready, session | `session` increases each time the counter restarts |
| room\_events | room\_id, at, type, detail | entry, exit, counter restart, calibrated, count reset, offline, online |
| room\_state | room\_id, at, state, raw\_count, co2\_slope | Written only when the state changes |
| alerts | id, room\_id, type, started\_at, ended\_at, acknowledged\_by | Open while `ended_at` is empty |

**Device-facing endpoints**

| Endpoint | Used by | Behaviour |
| --- | --- | --- |
| `POST /api/sensor-data` | Air node, unchanged | Validates and stores; replies 200 quickly so the board is not held up |
| Poll `GET http://<counter>/data` every 1 s | Backend poller, v1 | Works only while the backend is on the counter's network |
| `POST /api/counter-data` | Counter node, after firmware change | Same fields plus device ID, uptime and restart number |

**App-facing endpoints**

| Endpoint | Returns |
| --- | --- |
| `GET /api/rooms` | Rooms with current state, count, CO2 and freshness |
| `GET /api/rooms/{id}/live` | Full current snapshot for the room detail screen |
| `GET /api/rooms/{id}/history?from&to&step` | Downsampled CO2, temperature, humidity and count series |
| `GET /api/rooms/{id}/events?from&to` | Event log entries |
| `WS /api/live` | Pushes room snapshots for the rooms the app subscribes to; app falls back to 5 s polling if the socket drops |
| `GET /api/devices`, `PUT /api/devices/{id}` | Device list; assign a device to a room |
| `GET /api/alerts`, `POST /api/alerts/{id}/ack` | Alert list; acknowledge |
| `PUT /api/rooms/{id}/thresholds` | Update a room's thresholds (admin) |
| `POST /api/rooms/{id}/reset-count` | Zero the room's count (admin, logged) |
| `GET /api/export.csv?room&from&to` | CSV of readings and events |

## Edge cases and failure handling

Every case below comes from how the two sketches behave today; each has a defined backend and app response.

| Case | What happens on the device | Backend response | App shows |
| --- | --- | --- | --- |
| Counter restarts | `entries` and `exits` drop to 0 | Detects a drop in either value, starts a new session, keeps the running total | "Counter restarted" event; count continues |
| Counter calibrated with someone in the doorway | Baseline is wrong; false or missed counts | Flags rooms where `baseline_ready` turned true while CO2 was rising | Warning on the device chip; recalibrate prompt (P2) |
| Counter sensor fails to start | Web page still served, `sensor_ready` false | Marks device faulty, room uses CO2 only | Red device chip; room state from CO2 |
| Two people cross together | Counted as one | Cannot correct live; drift rule catches it later | "Estimate" label on every count |
| Air node clock not synced | `timestamp` is `time_not_synchronized` | Uses `received_at`; stores `time_synced = false` | Nothing unless the device stays unsynced for 10 min |
| Timestamp written as `+0530` | Valid but not strict ISO 8601 | Parser accepts `+HHMM` as well as `+HH:MM` | Nothing |
| SCD40 warming up | Prints "not ready" and sends nothing for about 5 s | No special handling | First reading appears after a short delay |
| CO2 outside 400 to 5,000 ppm | SCD40's specified range is exceeded | Stores value, marks it out of range | Value shown with a "check sensor" note |
| Wi-Fi drops | Air readings are lost; counter keeps counting in RAM | Marks device stale at 15 s and offline at 60 s | Gap in charts; offline chip |
| Backend cannot reach counter | Poll fails (different network, IP changed) | Marks counter offline; retries with backoff | Offline chip; fixed by counter push firmware |
| Counter IP changes after reboot | Hotspot or router hands out a new address | Reserve a fixed IP on the router, or switch to push | Same as above |
| Duplicate device ID | Two boards flashed with the same `DEVICE_ID` | Detects two different uptimes interleaving; rejects the newcomer | Alert to admin |
| Room with only one device | No fusion possible | Uses single-sensor rules | Missing panel shows "No sensor fitted" |
| Phone loses network | App cannot reach backend | None | Banner "Showing data from HH:MM"; no fake live values |

## Firmware changes needed

The app works with today's firmware through the backend poller, but five small firmware changes make it reliable beyond one desk.

| Change | Device | Priority | Why |
| --- | --- | --- | --- |
| Push counts to the backend every 1 s and on each crossing, with device ID, uptime and restart number | Counter | P0 | Removes the same-network requirement and makes restarts easy to detect |
| Make Wi-Fi start non-blocking (as the counter sketch already does) | Air node | P0 | Today the board reads nothing until Wi-Fi connects |
| Add Wi-Fi signal strength and firmware version to every payload | Both | P1 | Feeds the device health screen |
| Keep the last 10 min of readings during a Wi-Fi drop and send them on reconnect | Air node | P1 | Removes gaps in history |
| Authenticated `reset` and `recalibrate` commands, delivered in the backend's reply to each push | Counter | P1/P2 | Lets admins fix drift without visiting the room |
| Device API key in a request header; credentials moved out of the source file | Both | P1 | Stops anyone on the network posting fake readings |

**Running both sensors on one ESP32 (optional)**

Both sketches use the same I2C pins (SDA 21, SCL 22) and the sensors have different addresses, so one board can carry both. Three changes are needed:

1. Lower the I2C clock from 1 MHz to 400 kHz, the SCD40's maximum. The VL53L8CX still works but takes a few seconds longer to load its firmware at start.
2. Read the SCD40 every 5 s without blocking the counter's frame loop, which runs at 15 frames per second.
3. Send one combined payload with both the air values and the counts, under one device ID per room.

## Performance, security and privacy

The system stores counts and air values only, never who entered, and every link carrying them is authenticated before the pilot leaves the lab.

**Performance**

- Live data in the app at most 6 s old on the local network and 8 s over the internet (p95).
- Room overview loads in under 2 s for 100 rooms on a mid-range Android phone.
- History charts draw at most 500 points per series; the backend downsamples longer ranges.
- Backend handles 200 devices at 1 message per second each without queueing.

**Security**

- Each device sends an API key; the backend rejects unknown or unassigned devices.
- The app logs in with a role (Warden, Admin, Installer); reset, thresholds and device assignment are admin-only.
- HTTPS for every link that leaves the local network; plain HTTP only on the lab hotspot.
- Wi-Fi and OTA passwords move out of the source code, and the OTA password is changed from the sample value before any deployment.
- Devices sit on a separate network for sensors, not the student Wi-Fi.

**Privacy**

- The time-of-flight sensor sees depth only, not faces; the spec does not add cameras or phone tracking.
- Data is stored per room, never per student.
- Students are told in writing what is measured, why, and for how long it is kept (30 days raw, 1 year summarised).

## Success metrics

| Metric | Type | Target | How measured |
| --- | --- | --- | --- |
| Count accuracy | Leading | 90% of 50 staged crossings counted correctly (stretch 95%) | Manual tally against the event log |
| Room state accuracy | Leading | 90% agreement with a person's spot checks over 2 weeks | Twice-daily checks during the pilot |
| Data freshness | Leading | 6 s p95 on the local network | Backend timestamps against app render time |
| Device uptime | Leading | 99% of minutes with fresh data per device | Device health table |
| Vacant hours found | Lagging | Vacant-with-power hours per room per week, reported after 1 month | History analytics, once power status is measured |

## Non-goals

- **Switching lights or AC in v1.** The data must be trusted first; control comes in phase 3.
- **Identifying people.** Counts only, for privacy and because the sensors cannot do it reliably.
- **Separating people walking shoulder to shoulder.** The 8x8 sensor cannot do it; the drift rule covers the error.
- **An iOS release for the pilot.** Wardens' phones decide this later; Flutter keeps it cheap to add.
- **Billing or per-student energy charges.** A separate policy decision for the administration.

## Phases

1. **Demo, one room.** Both devices on one hotspot, backend poller, room detail and history screens, device chips. Gate: the 50-crossing test passes.
2. **Pilot, one floor.** Counter push firmware, overview screen, alerts, device registry, logins. Gate: two weeks at 99% device uptime.
3. **Automation.** Relays and IR on the same boards, lights/AC status in the app, manual override, energy report.

## Open questions

- [ ] Does a Twinergy server already run at the address in the air node code, and should the app use it? (Professor, blocking)
- [ ] Is the counter meant for a single hostel room or a common-area door, given capacity is set to 100? (Professor, blocking)
- [ ] One ESP32 per room carrying both sensors, or two separate boards? (Engineering, before the pilot)
- [ ] Which Wi-Fi will the devices use in the hostel: a separate sensor network or a router per floor? (Institute IT)
- [ ] Who are the pilot's wardens, and do they use Android? (Administration)
- [ ] Is a written notice to students enough, or is formal approval needed for occupancy sensing? (Administration)
