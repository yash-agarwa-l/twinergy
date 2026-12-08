import { runRetention } from '../db/retention.js'
import type { Store } from '../db/store.js'
import { HOUR_MS } from '../time/ist.js'
import type { Engine } from './engine.js'

const TICK_MS = 5_000

export interface Logger {
  error(obj: unknown, msg?: string): void
  info(obj: unknown, msg?: string): void
}

/** Does the I/O around the pure rules: evaluates every room each 5 s and prunes old rows hourly. */
export function startTicker(store: Store, engine: Engine, log: Logger): () => void {
  let lastRetention = 0
  const tick = (): void => {
    const now = Date.now()
    try {
      engine.evaluateAll(now, { record: true })
      if (now - lastRetention >= HOUR_MS) {
        lastRetention = now
        const pruned = runRetention(store, now)
        log.info(pruned, 'retention finished')
      }
    } catch (err) {
      log.error(err, 'ticker failed')
    }
  }
  tick()
  const timer = setInterval(tick, TICK_MS)
  return () => clearInterval(timer)
}
