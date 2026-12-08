import type { App } from '../app.js'
import { ingestAir } from '../ingest/air.js'
import { ingestCounter } from '../ingest/counter.js'
import { DAY_MS, MINUTE_MS } from '../time/ist.js'
import { seedMinutes, seedPastAlertsAndEvents } from './history.js'
import { RoomSim } from './roomSim.js'
import { HOSTEL, NEW_DEVICE_ID, SCENARIOS } from './scenarios.js'
import { NewDeviceSim } from './simulator.js'

const LIVE_WARMUP_MS = 90 * MINUTE_MS
const STEP_MS = 5_000
const EVALUATE_EVERY_MS = 30_000

export interface Seeded {
  sims: RoomSim[]
  fresh: NewDeviceSim
}

/** Builds 7 days of summaries, past alerts and 90 minutes of raw data using the real ingest and engine code. */
export function seedDemo(app: App, now: number): Seeded {
  const { store, engine } = app
  const rooms = SCENARIOS.map((sc) => {
    const id = sc.name.toLowerCase()
    store.rooms.insert({ id, hostel: HOSTEL, floor: sc.floor, name: sc.name, capacity: sc.capacity }, now - 8 * DAY_MS)
    const t0 = now - LIVE_WARMUP_MS
    for (const [deviceId, type] of [[sc.airId, 'air'], [sc.counterId, 'counter']] as const) {
      if (!deviceId) continue
      store.devices.insert(deviceId, type, t0)
      store.devices.setRoom(deviceId, id)
    }
    return { id, scenario: sc }
  })

  seedMinutes(store, rooms, now - 7 * DAY_MS, now - LIVE_WARMUP_MS)
  seedPastAlertsAndEvents(store, engine, rooms, now)

  const start = now - LIVE_WARMUP_MS
  const sims = SCENARIOS.map((sc) => new RoomSim(sc, now, start))
  const fresh = new NewDeviceSim(NEW_DEVICE_ID, now - 2 * 3_600_000)
  const quiet = { ...engine, evaluateRoom: () => undefined, evaluateUnassigned: () => undefined }

  for (let t = start; t <= now; t += STEP_MS) {
    store.tx(() => {
      for (const sim of sims) {
        sim.step(t)
        const counter = sim.counterPayload(t)
        if (counter) {
          ingestCounter(
            store,
            quiet,
            {
              deviceId: counter.device_id,
              entries: counter.entries,
              exits: counter.exits,
              sensorReady: counter.sensor_ready,
              baselineReady: counter.baseline_ready,
              uptimeMs: counter.uptime_ms,
              restartNumber: counter.restart_number,
              rssi: null,
              firmware: 'counter-2.0.1',
              payload: counter,
            },
            t,
          )
        }
        const air = sim.airPayload(t)
        if (air) ingestAir(store, quiet, air, t)
      }
      ingestAir(store, quiet, fresh.payload(t), t)
      if ((t - start) % EVALUATE_EVERY_MS === 0 && t > start) {
        for (const room of rooms) engine.evaluateRoom(room.id, t, { record: true })
      }
    })
  }
  return { sims, fresh }
}
