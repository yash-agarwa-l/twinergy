export const IST_OFFSET_MS = 19_800_000
export const MINUTE_MS = 60_000
export const HOUR_MS = 3_600_000
export const DAY_MS = 86_400_000

export function istDayStart(t: number): number {
  return Math.floor((t + IST_OFFSET_MS) / DAY_MS) * DAY_MS - IST_OFFSET_MS
}

export function istDateString(t: number): string {
  return new Date(t + IST_OFFSET_MS).toISOString().slice(0, 10)
}

export function formatIst(t: number): string {
  return `${new Date(t + IST_OFFSET_MS).toISOString().slice(0, 19)}+05:30`
}

/** Monday = 0 */
export function istWeekday(t: number): number {
  return (Math.floor((t + IST_OFFSET_MS) / DAY_MS) + 3) % 7
}

export function istHour(t: number): number {
  return Math.floor((((t + IST_OFFSET_MS) % DAY_MS) + DAY_MS) % DAY_MS / HOUR_MS)
}

const OFFSET_TIMESTAMP = /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2}):(\d{2})(?:\.\d+)?(Z|[+-]\d{2}:?\d{2})?$/
const DATE_ONLY = /^(\d{4})-(\d{2})-(\d{2})$/

/** Accepts +05:30, +0530 and Z; a missing offset means IST. Returns null when unparseable. */
export function parseTimestamp(text: string): number | null {
  const m = OFFSET_TIMESTAMP.exec(text.trim())
  if (!m) return null
  const [, y, mo, d, h, mi, s, zone] = m
  const local = Date.UTC(Number(y), Number(mo) - 1, Number(d), Number(h), Number(mi), Number(s))
  if (Number.isNaN(local)) return null
  let offsetMs = IST_OFFSET_MS
  if (zone === 'Z') offsetMs = 0
  else if (zone) {
    const digits = zone.replace(':', '')
    const sign = digits.startsWith('-') ? -1 : 1
    offsetMs = sign * (Number(digits.slice(1, 3)) * HOUR_MS + Number(digits.slice(3, 5)) * MINUTE_MS)
  }
  return local - offsetMs
}

/** Query parameters: an instant, or a bare date meaning that IST midnight. */
export function parseInstant(text: string): number | null {
  const m = DATE_ONLY.exec(text.trim())
  if (m) return Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])) - IST_OFFSET_MS
  return parseTimestamp(text)
}
