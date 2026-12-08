import type { AirPayload } from '../ingest/schemas.js'
import { RoomSim } from './roomSim.js'

export interface PostTarget {
  baseUrl: string
  deviceKey: string | null
}

async function post(target: PostTarget, path: string, body: object): Promise<void> {
  const headers: Record<string, string> = { 'content-type': 'application/json' }
  if (target.deviceKey) headers['x-device-key'] = target.deviceKey
  const res = await fetch(`${target.baseUrl}${path}`, { method: 'POST', headers, body: JSON.stringify(body) })
  if (!res.ok) throw new Error(`${path} answered ${res.status}`)
}

/** An air node nobody has assigned to a room yet. */
export class NewDeviceSim {
  private co2 = 520
  constructor(
    readonly deviceId: string,
    private readonly boot: number,
  ) {}

  payload(now: number): AirPayload {
    this.co2 += (Math.random() - 0.5) * 12
    return {
      device_id: this.deviceId,
      sensor: 'SCD40',
      co2_ppm: Math.round(this.co2),
      temperature_c: 25.1,
      relative_humidity_pct: 48.3,
      timestamp: 'time_not_synchronized',
      uptime_ms: now - this.boot,
    }
  }
}

/** Sends through the real HTTP endpoints: the counter every second, air every 5 s. */
export function startSimulator(
  target: PostTarget,
  sims: RoomSim[],
  fresh: NewDeviceSim,
  onError: (err: unknown) => void,
): () => void {
  let tick = 0
  const timer = setInterval(() => {
    const now = Date.now()
    tick++
    const sends: Promise<void>[] = []
    for (const sim of sims) {
      sim.step(now)
      const counter = sim.counterPayload(now)
      if (counter) sends.push(post(target, '/api/counter-data', counter))
      const air = tick % 5 === 0 ? sim.airPayload(now) : null
      if (air) sends.push(post(target, '/api/sensor-data', air))
    }
    if (tick % 5 === 0) sends.push(post(target, '/api/sensor-data', fresh.payload(now)))
    void Promise.allSettled(sends).then((results) => {
      for (const r of results) if (r.status === 'rejected') onError(r.reason)
    })
  }, 1000)
  return () => clearInterval(timer)
}
