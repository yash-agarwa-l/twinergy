import type { DeviceStatus, Freshness, Thresholds } from '../types.js'

export function freshnessOf(updatedAt: number, now: number, t: Thresholds): Freshness {
  const ageSec = (now - updatedAt) / 1000
  if (ageSec < t.staleAfterSec) return 'live'
  if (ageSec < t.offlineAfterSec) return 'stale'
  return 'offline'
}

export function deviceStatusOf(lastSeen: number, sensorReady: boolean | null, now: number, t: Thresholds): DeviceStatus {
  const f = freshnessOf(lastSeen, now, t)
  if (f === 'offline') return 'offline'
  if (sensorReady === false) return 'faulty'
  return f === 'live' ? 'online' : 'stale'
}
