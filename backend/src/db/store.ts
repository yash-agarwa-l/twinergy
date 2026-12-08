import { mkdirSync } from 'node:fs'
import { dirname } from 'node:path'
import { DatabaseSync } from 'node:sqlite'
import { createAirRepo } from './air.js'
import { createAlertsRepo } from './alerts.js'
import { createCounterRepo } from './counter.js'
import { createDevicesRepo } from './devices.js'
import { createEventsRepo } from './events.js'
import { createMinutesRepo } from './minutes.js'
import { createRoomsRepo } from './rooms.js'
import { createRuntimeRepo } from './runtime.js'
import { SCHEMA } from './schema.js'

export function createStore(path: string) {
  if (path !== ':memory:') mkdirSync(dirname(path), { recursive: true })
  const db = new DatabaseSync(path)
  db.exec('PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL; PRAGMA busy_timeout = 5000;')
  db.exec(SCHEMA)

  let depth = 0
  /** Nested calls join the outer transaction. */
  function tx<T>(fn: () => T): T {
    if (depth > 0) return fn()
    db.exec('BEGIN IMMEDIATE')
    depth++
    try {
      const result = fn()
      db.exec('COMMIT')
      return result
    } catch (err) {
      db.exec('ROLLBACK')
      throw err
    } finally {
      depth--
    }
  }

  return {
    tx,
    close: () => db.close(),
    rooms: createRoomsRepo(db),
    devices: createDevicesRepo(db),
    air: createAirRepo(db),
    counter: createCounterRepo(db),
    events: createEventsRepo(db),
    alerts: createAlertsRepo(db),
    minutes: createMinutesRepo(db),
    runtime: createRuntimeRepo(db),
  }
}
export type Store = ReturnType<typeof createStore>
