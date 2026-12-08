import type { AlertType, DeviceStatus, DeviceType } from '../types.js'
import { MINUTE_MS } from '../time/ist.js'

export const CO2_HIGH_AFTER_MS = 10 * MINUTE_MS
export const DUPLICATE_WINDOW_MS = 2 * MINUTE_MS

export interface AlertCondition {
  type: AlertType
  deviceId: string | null
  message: string
}

export interface DeviceFacts {
  deviceId: string
  type: DeviceType
  status: DeviceStatus
  sensorReady: boolean | null
  baselineReady: boolean | null
  dupLastAt: number | null
}

export interface ConditionInput {
  now: number
  capacity: number
  co2HighPpm: number
  devices: DeviceFacts[]
  drifted: boolean
  rawCount: number | null
  highSince: number | null
}

export function deviceConditions(d: DeviceFacts, now: number): AlertCondition[] {
  const out: AlertCondition[] = []
  if (d.status === 'offline') out.push({ type: 'device_offline', deviceId: d.deviceId, message: `${d.deviceId} is offline` })
  if (d.dupLastAt !== null && now - d.dupLastAt < DUPLICATE_WINDOW_MS) {
    out.push({
      type: 'duplicate_device',
      deviceId: d.deviceId,
      message: `Two boards are sending as ${d.deviceId}; the newcomer is being rejected`,
    })
  }
  if (d.type === 'counter' && d.status !== 'offline') {
    if (d.baselineReady === false) {
      out.push({ type: 'counter_uncalibrated', deviceId: d.deviceId, message: `${d.deviceId} has no doorway calibration` })
    }
    if (d.sensorReady === false) {
      out.push({ type: 'sensor_fault', deviceId: d.deviceId, message: `${d.deviceId} reports its sensor is not ready` })
    }
  }
  return out
}

export function roomConditions(i: ConditionInput): AlertCondition[] {
  const out = i.devices.flatMap((d) => deviceConditions(d, i.now))
  if (i.drifted) {
    out.push({ type: 'count_drift', deviceId: null, message: 'The door count looks wrong and may need a reset' })
  }
  if (i.rawCount !== null && i.rawCount > i.capacity) {
    out.push({ type: 'over_capacity', deviceId: null, message: `${i.rawCount} people counted, capacity is ${i.capacity}` })
  }
  if (i.highSince !== null && i.now - i.highSince >= CO2_HIGH_AFTER_MS) {
    out.push({ type: 'co2_high', deviceId: null, message: `CO2 has been above ${i.co2HighPpm} ppm for 10 minutes` })
  }
  return out
}
