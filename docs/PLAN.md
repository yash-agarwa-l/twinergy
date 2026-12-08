# Build plan

Sources of truth: [SPEC.md](SPEC.md) for behaviour, [API.md](API.md) for the wire format, this file for structure and looks.

## Scope

In: every P0 in the spec, plus filters/sort, summary strip, ventilation hint, reset count, heatmap, daily summary, CSV export, acknowledge, per-room thresholds, device detail.
Out for now: logins and roles, push notifications, installer check screen, floor-level threshold defaults, remote recalibration, lights/AC control, firmware.

## Backend (`backend/`)

TypeScript on Node 24, Fastify, zod, SQLite through the built-in `node:sqlite` (still marked experimental in Node 24, fine for a demo; no database server to run; all SQL stays in `src/db/` so PostgreSQL can replace it).

```
src/
  main.ts  app.ts  config.ts
  db/        schema + repositories (the only place with SQL)
  ingest/    device payload schemas, air + counter ingest, poller
  engine/    pure room-state rules, CO2 stats, alert rules, 5 s ticker
  routes/    device, rooms, devices, alerts, export, live (WebSocket)
  demo/      seed + simulator
```

Decisions where the spec is open or conflicts with itself:
- Rule 5 (drifted) is checked before rule 2, because rule 2 depends on it.
- Count 0 and CO2 not rising, but the vacancy timeout has not passed: no spec rule matches. State is `likely_vacant`, reason "Confirming the room is empty". `drifted` is false, so it is distinct from rule 5.
- Reset count is an offset stored by the backend, so it needs no firmware support (definition in API.md).
- Readings, snapshots and events store `room_id` on arrival, so moving a device does not rewrite history.
- Vacancy needs both a count of 0 and non-rising CO2 for the whole timeout.
- A counter that is uncalibrated, faulty or offline does not contribute a count: the room uses the CO2-only rules. An offline air node leaves the count-only rules.
- Rule 5 says CO2 "falling for 30 min". A room that already sits at its empty level cannot keep falling, so the rule is "not rising, and within the margin on average over the window".
- The spec's `room_state` history table is not kept. `room_runtime` holds the current state and `room_minutes` counts occupied and vacant time, where only confirmed `vacant` counts as vacant.
- Readings from unassigned devices are not stored.
- `counter_snapshots` is written on change and once a minute, not every second.
- `room_minutes` holds the one-minute summaries (kept 1 year). Raw rows are kept 30 days. History up to 2 h reads raw rows; longer ranges, heatmap and daily read `room_minutes`.

## App (`app/lib/`)

Four layers; imports only point downwards in this list, and `domain` imports nothing from Flutter.

```
presentation/  router, theme, widgets/ (shared), screens/<name>/
application/   Riverpod providers and notifiers: live rooms, filters, history, alerts, devices, settings, actions
data/          api client, live socket, DTO mapping, repository implementations, settings storage
domain/        entities/, repositories/ (abstract), services/ (pure logic such as freshness)
```
`presentation` uses `application` and `domain`, never `data`. `application` depends on the abstract repositories; the implementations are bound in `main.dart` with provider overrides.

Riverpod 3 without code generation, go_router, `http`, `web_socket_channel`. Plain immutable Dart classes, no freezed. Charts are `CustomPainter`.

Never show old values as live: freshness is recomputed on the phone every second from `updatedAt` and the server clock offset, so a dead connection greys values out without any message arriving.

## Design

From the approved HTML mockup. Warm, quiet, thin lines, one burgundy accent.

| Token | Light | Dark |
| --- | --- | --- |
| background | #FCFBF9 | #0A0A0C |
| card | #FFFFFF | #111113 |
| border | stone-200 #E7E5E4 at 80% | white 5% |
| hairline inside cards | #F5F5F4 | white 5% |
| text strong / body / muted | #1C1917 / #44403C / #78716C | #FFFFFF / #D6D3D1 / #A8A29E |
| brand | #711E32 | #E2B7C1 |
| brand tint (chip fill) | brand 5%, border 10% | white 5% |
| gold (attention) | #B59A59 (text #7F6830) | #B59A59 |
| good: fg / fill | #047857 / #ECFDF5 | #34D399 / #022C22 at 40% |
| elevated: fg / fill / border | #B45309 / #FFFBEB / #FEF3C7 | #FBBF24 / #451A03 at 30% / #78350F at 30% |
| high: fg / fill / border | #BE123C / #FFF1F2 / #FFE4E6 | #FB7185 / #4C0519 at 40% / #881337 at 30% |

- Inter (bundled) at weights 300, 400, 500 only. Sizes: 60 hero count, 24 card count, 20 room title, 18 section title and metric value, 14 body, 12 secondary, 11 minimum. Letter spacing -0.025em from 18 up. Small section labels are 12, medium, uppercase, 0.1em.
- Page padding 24; 40 between sections, 12 between header and card. Cards: radius 24 for the hero, 16 for the rest; 1 px border; shadow 0 1 2 black 5%. Metric tiles radius 16, padding 12. Chips are pills, small tags radius 6.
- Header: "TWINERGY" 20 medium in brand, icons on the right, translucent blurred background, hairline below. Bottom bar: translucent and blurred, icon 22 over a 12 medium label, selected item in brand, red dot on Alerts when any are active. Tabs: Overview, Alerts, Devices, Settings.
- Solar icons, outline style (`solar_icons`, `SolarIconsOutline`).
- Hero room card: name and "Block J • 4th Floor" left, state chip with a dot right; 60 px count with "people inside"; three tiles (CO2 tinted by band, temperature, humidity); small 1 h occupancy bars in brand; last event row under a hairline.
- Room tiles: two per row; name and state dot, count 24, state label and ppm tag. Rooms needing attention get a gold border and a 2 px gold top line.
- Width is capped at 560 and centred on large screens.
- Colour never carries meaning alone: bands always have a word (Good, Elevated, High).

State chip: occupied = brand "Occupied"; likely_occupied = amber "Likely occupied"; vacant = stone "Vacant"; likely_vacant = amber "Likely vacant"; unknown = grey "Unknown". On the hero card and the room screen `stateReason` is shown under the chip; on room tiles a drifted room says "Verify count" instead of "Likely vacant". Otherwise "confirming empty" and "count drifted" look the same.

Settings tab (there are no logins): server address with a connection test, theme, optional admin key, and your name, which is sent as `by` on acknowledge and reset.

Two things in the mockup are not built because they contradict the spec:
- The "Ghost load" alert says rising CO2 in an empty room means the AC is on. AC does not produce CO2; people do. The spec reads this as "Someone may be inside", and so does the app.
- The "Gateway North" row: the system has no gateways. The list shows the real devices.
