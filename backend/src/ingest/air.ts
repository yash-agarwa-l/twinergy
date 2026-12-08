import type { Store } from '../db/store.js'
import type { Engine } from '../engine/engine.js'
import { parseTimestamp } from '../time/ist.js'
import { DEFAULT_THRESHOLDS } from '../types.js'
import { checkBoot } from './boot.js'
import { ensureDevice } from './register.js'
import type { AirPayload } from './schemas.js'

export function offlineMs(store: Store, roomId: string | null): number {
  return (roomId ? (store.rooms.get(roomId)?.thresholds ?? DEFAULT_THRESHOLDS) : DEFAULT_THRESHOLDS).offlineAfterSec * 1000
}

export interface IngestResult {
  rejected: boolean
}

export function ingestAir(store: Store, engine: Engine, p: AirPayload, now: number): IngestResult {
  let roomId: string | null = null
  const rejected = store.tx(() => {
    const device = ensureDevice(store, p.device_id, 'air', now)
    roomId = device.roomId
    const uptime = p.uptime_ms ?? null
    if (uptime !== null) {
      const check = checkBoot(store, device, now, uptime, null, null, offlineMs(store, device.roomId))
      if (check.kind === 'duplicate' && !check.switchBack) return true
      if (check.switchBack) store.devices.dropLastRestart(device.deviceId)
      else if (check.kind === 'restart') store.devices.addRestart(device.deviceId, now)
    }

    const deviceTime = p.timestamp ? parseTimestamp(p.timestamp) : null
    store.devices.recordSeen(device.deviceId, {
      lastSeen: now,
      uptimeMs: uptime,
      rssi: p.rssi ?? null,
      firmware: p.firmware ?? null,
      timeSynced: deviceTime !== null,
      sensorReady: null,
      baselineReady: null,
      lastPayload: JSON.stringify(p),
    })
    if (device.roomId) {
      store.air.insert({
        roomId: device.roomId,
        deviceId: device.deviceId,
        receivedAt: now,
        deviceTime: deviceTime === null ? null : new Date(deviceTime).toISOString(),
        timeSynced: deviceTime !== null,
        co2: p.co2_ppm,
        temperature: p.temperature_c,
        humidity: p.relative_humidity_pct,
        uptimeMs: uptime,
      })
      store.minutes.add(device.roomId, now, { co2: p.co2_ppm, temperature: p.temperature_c, humidity: p.relative_humidity_pct })
    }
    return false
  })
  if (roomId) engine.evaluateRoom(roomId, now, { trigger: 'air' })
  else engine.evaluateUnassigned(now)
  return { rejected }
}
