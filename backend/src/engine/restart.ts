export const BOOT_TOLERANCE_MS = 10_000
export const UINT32 = 4_294_967_296

export interface BootObservation {
  receivedAt: number
  uptimeMs: number
}

export interface BootMemory {
  /** the accepted board */
  last: BootObservation | null
  /** the boot before the most recent restart */
  prev: BootObservation | null
  /** a board that was judged to share the ID and is being turned away */
  rejected: BootObservation | null
  restartNumber: number | null
}

export interface BootCheck {
  kind: 'first' | 'same' | 'restart' | 'duplicate'
  /** The counter restarted by the push rules in API.md, so its counts start again from zero. */
  restarted: boolean
  /** Duplicate found right after the newcomer was accepted as a restart: undo that restart, keep the older board. */
  switchBack: boolean
  prev: BootObservation | null
  rejected: BootObservation | null
}

/** Observed minus expected uptime, folded into the 32-bit millis() wrap. */
function drift(base: BootObservation, obs: BootObservation): number {
  const expected = base.uptimeMs + (obs.receivedAt - base.receivedAt)
  let d = (((obs.uptimeMs - expected) % UINT32) + UINT32) % UINT32
  if (d > UINT32 / 2) d -= UINT32
  return d
}

/** The same boot: uptime advanced with the clock, or wrapped past 2^32; any other decrease is a restart. */
function sameBoot(base: BootObservation, obs: BootObservation): boolean {
  if (Math.abs(drift(base, obs)) > BOOT_TOLERANCE_MS) return false
  if (obs.uptimeMs >= base.uptimeMs) return true
  return base.uptimeMs + (obs.receivedAt - base.receivedAt) >= UINT32 - BOOT_TOLERANCE_MS
}

/**
 * Compares a pushed observation with what is remembered of the device. A single change of boot time is a restart;
 * returning to the earlier boot time means two boards share the ID. offlineMs is how long the accepted board must
 * be silent before the other one is taken as its replacement.
 */
export function judgeBoot(mem: BootMemory, obs: BootObservation, restartNumber: number | null, offlineMs: number): BootCheck {
  const { last, prev, rejected } = mem
  const keep = { prev, rejected }
  if (!last) return { kind: 'first', restarted: false, switchBack: false, ...keep }

  const numberChanged = restartNumber !== null && mem.restartNumber !== null && restartNumber !== mem.restartNumber
  if (sameBoot(last, obs) && !numberChanged) return { kind: 'same', restarted: false, switchBack: false, ...keep }

  if (rejected && sameBoot(rejected, obs)) {
    if (obs.receivedAt - last.receivedAt <= offlineMs) {
      return { kind: 'duplicate', restarted: false, switchBack: false, prev, rejected: obs }
    }
    return { kind: 'restart', restarted: true, switchBack: false, prev: last, rejected: null }
  }

  if (prev && sameBoot(prev, obs) && Math.abs(drift(prev, obs)) < Math.abs(drift(last, obs))) {
    return { kind: 'duplicate', restarted: false, switchBack: true, prev: null, rejected: last }
  }

  const uptimeWentDown = obs.uptimeMs < last.uptimeMs
  const bootMovedLater = drift(last, obs) < -BOOT_TOLERANCE_MS
  return {
    kind: 'restart',
    restarted: numberChanged || uptimeWentDown || (restartNumber === null && bootMovedLater),
    switchBack: false,
    prev: last,
    rejected: null,
  }
}
