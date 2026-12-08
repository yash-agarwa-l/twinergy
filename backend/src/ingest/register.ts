import type { DeviceRow } from '../db/devices.js'
import type { Store } from '../db/store.js'
import { AppError } from '../errors.js'
import type { DeviceType } from '../types.js'

export const MAX_UNASSIGNED = 20

export function ensureDevice(store: Store, deviceId: string, type: DeviceType, now: number): DeviceRow {
  const existing = store.devices.get(deviceId)
  if (existing) {
    if (existing.type !== type) {
      throw new AppError(409, 'device_type_mismatch', `${deviceId} is registered as a ${existing.type} device`)
    }
    return existing
  }
  if (store.devices.countUnassigned() >= MAX_UNASSIGNED) {
    throw new AppError(403, 'too_many_unassigned', 'Too many unassigned devices; assign or wait for old ones to expire')
  }
  store.devices.insert(deviceId, type, now)
  const created = store.devices.get(deviceId)
  if (!created) throw new Error('device insert failed')
  return created
}
