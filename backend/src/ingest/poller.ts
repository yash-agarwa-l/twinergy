import type { CounterPollTarget } from '../config.js'
import type { Store } from '../db/store.js'
import type { Engine } from '../engine/engine.js'
import type { Logger } from '../engine/ticker.js'
import { ingestCounter } from './counter.js'
import { polledCounter } from './schemas.js'

const BASE_DELAY_MS = 1_000
const MAX_DELAY_MS = 30_000
const TIMEOUT_MS = 3_000

export function startPoller(targets: CounterPollTarget[], store: Store, engine: Engine, log: Logger): () => void {
  let stopped = false
  const timers = new Set<NodeJS.Timeout>()

  function poll(target: CounterPollTarget, delay: number): void {
    const timer = setTimeout(async () => {
      timers.delete(timer)
      if (stopped) return
      let next = BASE_DELAY_MS
      try {
        const res = await fetch(`${target.url}/data`, { signal: AbortSignal.timeout(TIMEOUT_MS) })
        if (!res.ok) throw new Error(`HTTP ${res.status}`)
        const data = polledCounter.parse(await res.json())
        ingestCounter(
          store,
          engine,
          {
            deviceId: target.deviceId,
            entries: data.entries,
            exits: data.exits,
            sensorReady: data.sensor_ready,
            baselineReady: data.baseline_ready,
            uptimeMs: null,
            restartNumber: null,
            rssi: null,
            firmware: null,
            payload: data,
          },
          Date.now(),
        )
      } catch (err) {
        next = Math.min(Math.max(delay, BASE_DELAY_MS) * 2, MAX_DELAY_MS)
        log.error({ device: target.deviceId, err: String(err), retryMs: next }, 'counter poll failed')
      }
      if (!stopped) poll(target, next)
    }, delay)
    timers.add(timer)
  }

  for (const t of targets) poll(t, 0)
  return () => {
    stopped = true
    for (const t of timers) clearTimeout(t)
  }
}
