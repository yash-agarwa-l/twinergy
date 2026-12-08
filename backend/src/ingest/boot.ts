import type { DeviceRow } from '../db/devices.js'
import type { Store } from '../db/store.js'
import { judgeBoot, type BootCheck } from '../engine/restart.js'

/** Runs restart/duplicate detection for a push with uptime and stores the chain; duplicates leave `last` untouched. */
export function checkBoot(
  store: Store,
  device: DeviceRow,
  now: number,
  uptimeMs: number,
  restartNumber: number | null,
  knownRestartNumber: number | null,
): BootCheck {
  const check = judgeBoot(
    {
      last: device.uptimeMs === null ? null : { receivedAt: device.lastSeen, uptimeMs: device.uptimeMs },
      prev:
        device.prevSeen === null || device.prevUptimeMs === null
          ? null
          : { receivedAt: device.prevSeen, uptimeMs: device.prevUptimeMs },
      restartNumber: knownRestartNumber,
    },
    { receivedAt: now, uptimeMs },
    restartNumber,
  )
  if (check.kind === 'duplicate') store.devices.setDup(device.deviceId, now)
  store.devices.setChain(device.deviceId, check.prev?.receivedAt ?? null, check.prev?.uptimeMs ?? null)
  return check
}
