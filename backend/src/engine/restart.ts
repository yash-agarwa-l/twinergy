export const BOOT_TOLERANCE_MS = 10_000
export const UINT32 = 4_294_967_296

export interface BootObservation {
  receivedAt: number
  uptimeMs: number
}

export interface BootMemory {
  last: BootObservation | null
  prev: BootObservation | null
  restartNumber: number | null
}

export interface BootCheck {
  kind: 'first' | 'same' | 'restart' | 'duplicate'
  /** The device itself restarted by the push rules in API.md (counts restart from zero). */
  restarted: boolean
  /** Observation of the earlier boot to remember afterwards. */
  prev: BootObservation | null
}

/** Observed minus expected uptime, folded into the 32-bit millis() wrap. */
function drift(base: BootObservation, obs: BootObservation): number {
  const expected = base.uptimeMs + (obs.receivedAt - base.receivedAt)
  let d = (((obs.uptimeMs - expected) % UINT32) + UINT32) % UINT32
  if (d > UINT32 / 2) d -= UINT32
  return d
}

/**
 * Compares a pushed observation with what is remembered of the device. A single change of boot time is a restart;
 * returning to the earlier boot time means two boards share the ID.
 */
export function judgeBoot(mem: BootMemory, obs: BootObservation, restartNumber: number | null): BootCheck {
  const last = mem.last
  if (!last) return { kind: 'first', restarted: false, prev: mem.prev }
  const numberChanged = restartNumber !== null && mem.restartNumber !== null && restartNumber !== mem.restartNumber
  const d = drift(last, obs)
  if (Math.abs(d) <= BOOT_TOLERANCE_MS && !numberChanged) return { kind: 'same', restarted: false, prev: mem.prev }
  if (mem.prev && !numberChanged && Math.abs(drift(mem.prev, obs)) <= BOOT_TOLERANCE_MS) {
    return { kind: 'duplicate', restarted: false, prev: obs }
  }
  const uptimeWentDown = obs.uptimeMs < last.uptimeMs && Math.abs(d) > BOOT_TOLERANCE_MS
  const bootMovedLater = d < -BOOT_TOLERANCE_MS
  return {
    kind: 'restart',
    restarted: numberChanged || uptimeWentDown || (restartNumber === null && bootMovedLater),
    prev: last,
  }
}
