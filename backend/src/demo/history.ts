import type { Store } from '../db/store.js'
import type { Engine } from '../engine/engine.js'
import { DAY_MS, HOUR_MS, MINUTE_MS, istHour, istWeekday } from '../time/ist.js'
import type { AlertType } from '../types.js'
import type { Scenario } from './scenarios.js'

interface RoomRef {
  id: string
  scenario: Scenario
}

/** Share of the room's capacity that is usually in use at an IST hour. */
function presence(t: number): number {
  const h = istHour(t)
  const weekend = istWeekday(t) >= 5
  if (h < 7) return 0.8
  if (h < 9) return 0.55
  if (h < 17) return weekend ? 0.55 : 0.25
  if (h < 19) return 0.45
  return 0.8
}

/** Coarse minute-by-minute history for the days before the detailed simulation starts. */
export function seedMinutes(store: Store, rooms: RoomRef[], from: number, to: number): void {
  store.tx(() => {
    for (const { id, scenario: sc } of rooms) {
      let people = 0
      let desired = 0
      let co2 = sc.baseCo2
      for (let t = Math.floor(from / MINUTE_MS) * MINUTE_MS; t < to; t += MINUTE_MS) {
        if (Math.floor(t / MINUTE_MS) % 15 === 0) {
          desired = Math.max(0, Math.round(sc.capacity * presence(t) * (Math.random() * 1.4 - 0.35)))
        }
        let entries = 0
        let exits = 0
        if (people < desired && Math.random() < 0.25) {
          people++
          entries++
        } else if (people > desired && Math.random() < 0.25) {
          people--
          exits++
        }
        co2 += (sc.baseCo2 + people * sc.ppmPerPerson - co2) / 12 + (Math.random() - 0.5) * 6
        const air = sc.airId !== null
        const counted = sc.counterId !== null && sc.calibrated
        store.minutes.add(id, t, {
          co2: air ? co2 : undefined,
          temperature: air ? 23.5 + people * 0.3 + Math.random() * 0.4 : undefined,
          humidity: air ? 52 + people * 0.8 + Math.random() : undefined,
          count: counted ? people : undefined,
          entries: counted ? entries : 0,
          exits: counted ? exits : 0,
          occupied: people > 0,
          vacant: people === 0,
        })
      }
    }
  })
}

interface PastAlert {
  room: string
  type: AlertType
  deviceId: string | null
  message: string
  agoHours: number
  minutes: number
  ackBy: string | null
}

const PAST_ALERTS: PastAlert[] = [
  { room: 'J301', type: 'co2_high', deviceId: null, message: 'CO2 has been above 1200 ppm for 10 minutes', agoHours: 30, minutes: 42, ackBy: 'warden.rao' },
  { room: 'J405', type: 'device_offline', deviceId: 'Twinergy_ESP32_06', message: 'Twinergy_ESP32_06 is offline', agoHours: 52, minutes: 14, ackBy: null },
  { room: 'J401', type: 'count_drift', deviceId: null, message: 'The door count looks wrong and may need a reset', agoHours: 71, minutes: 95, ackBy: 'admin.iyer' },
  { room: 'J309', type: 'counter_uncalibrated', deviceId: 'Twinergy_Counter_04', message: 'Twinergy_Counter_04 has no doorway calibration', agoHours: 140, minutes: 300, ackBy: null },
  { room: 'J412', type: 'co2_high', deviceId: null, message: 'CO2 has been above 1200 ppm for 10 minutes', agoHours: 100, minutes: 25, ackBy: 'warden.rao' },
  { room: 'J308', type: 'sensor_fault', deviceId: 'Twinergy_Counter_03', message: 'Twinergy_Counter_03 reports its sensor is not ready', agoHours: 120, minutes: 8, ackBy: null },
]

export function seedPastAlertsAndEvents(store: Store, engine: Engine, rooms: RoomRef[], now: number): void {
  store.tx(() => {
    for (const a of PAST_ALERTS) {
      const room = rooms.find((r) => r.scenario.name === a.room)
      if (!room) continue
      const start = now - a.agoHours * HOUR_MS
      const id = store.alerts.open({ roomId: room.id, deviceId: a.deviceId, type: a.type, message: a.message, at: start })
      if (id === null) continue
      store.events.insert(room.id, start, 'alert_raised', a.message)
      store.alerts.close(id, start + a.minutes * MINUTE_MS)
      if (a.ackBy) store.alerts.acknowledge(id, a.ackBy, start + 5 * MINUTE_MS)
    }
    const j301 = rooms.find((r) => r.scenario.name === 'J301')
    const j401 = rooms.find((r) => r.scenario.name === 'J401')
    if (j301) engine.recordEvent(j301.id, now - 2 * DAY_MS, 'counter_restart', 'Counter restarted, count kept')
    if (j401) engine.recordEvent(j401.id, now - 3 * DAY_MS + 100 * MINUTE_MS, 'count_reset', 'Count reset from 2 to 0 by admin.iyer')
  })
}
