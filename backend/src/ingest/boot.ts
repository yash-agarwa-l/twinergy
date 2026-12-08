import type { DeviceRow } from '../db/devices.js'
import type { Store } from '../db/store.js'
import { judgeBoot, type BootCheck, type BootObservation } from '../engine/restart.js'

const observation = (seen: number | null, uptime: number | null): BootObservation | null =>
  seen === null || uptime === null ? null : { receivedAt: seen, uptimeMs: uptime }

/** Runs restart/duplicate detection for a push with uptime and stores what it learned about the device's boots. */
export function checkBoot(
  store: Store,
  device: DeviceRow,
  now: number,
  uptimeMs: number,
  restartNumber: number | null,
  knownRestartNumber: number | null,
  offlineMs: number,
): BootCheck {
  const check = judgeBoot(
    {
      last: device.uptimeMs === null ? null : { receivedAt: device.lastSeen, uptimeMs: device.uptimeMs },
      prev: observation(device.prevSeen, device.prevUptimeMs),
      rejected: observation(device.rejectedSeen, device.rejectedUptimeMs),
      restartNumber: knownRestartNumber,
    },
    { receivedAt: now, uptimeMs },
    restartNumber,
    offlineMs,
  )
  if (check.kind === 'duplicate') store.devices.setDup(device.deviceId, now)
  store.devices.setChain(device.deviceId, check.prev, check.rejected)
  return check
}
