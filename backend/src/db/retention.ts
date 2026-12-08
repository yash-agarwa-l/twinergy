import { DAY_MS } from '../time/ist.js'
import type { Store } from './store.js'

export const RAW_RETENTION_DAYS = 30
export const MINUTES_RETENTION_DAYS = 365
export const UNASSIGNED_EXPIRY_MS = DAY_MS

export interface PruneResult {
  air: number
  snapshots: number
  events: number
  minutes: number
  restarts: number
  devices: string[]
}

export function runRetention(store: Store, now: number): PruneResult {
  const raw = now - RAW_RETENTION_DAYS * DAY_MS
  const devices = store.devices.expireNeverAssigned(now - UNASSIGNED_EXPIRY_MS)
  for (const id of devices) store.alerts.closeForDevice(id, now)
  return {
    air: store.air.prune(raw),
    snapshots: store.counter.prune(raw),
    events: store.events.prune(raw),
    restarts: store.devices.pruneRestarts(raw),
    minutes: store.minutes.prune(now - MINUTES_RETENTION_DAYS * DAY_MS),
    devices,
  }
}
