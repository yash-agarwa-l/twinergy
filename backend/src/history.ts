import type { RoomRow } from './db/rooms.js'
import type { Store } from './db/store.js'
import { HOUR_MS, IST_OFFSET_MS, DAY_MS, istDateString, istDayStart, istHour, istWeekday } from './time/ist.js'
import type { RoomEvent } from './types.js'

export const MAX_POINTS = 500
const RAW_RANGE_MS = 2 * HOUR_MS
const EVENT_RANGE_MS = 24 * HOUR_MS
const COUNT_COVERS_MS = 90_000

export interface HistoryPoint {
  t: string
  co2: number | null
  temperature: number | null
  humidity: number | null
  count: number | null
}

export interface History {
  from: string
  to: string
  stepSeconds: number
  points: HistoryPoint[]
  events: RoomEvent[]
}

export interface DailySummary {
  date: string
  peakCount: number | null
  hoursOccupied: number
  hoursVacant: number
  avgCo2: number | null
  peakCo2: number | null
  minutesHighCo2: number
}

const round = (v: number | null, digits = 1): number | null => {
  if (v === null) return null
  const f = 10 ** digits
  return Math.round(v * f) / f
}

interface Bucket {
  co2: number[]
  temperature: number[]
  humidity: number[]
  count: number | null
}

function chooseStep(from: number, to: number, requested: number | null, raw: boolean): number {
  const floor = raw ? 5 : 60
  let step = Math.max(requested ?? floor, floor, Math.ceil((to - from) / 1000 / MAX_POINTS))
  if (!raw) step = Math.ceil(step / 60) * 60
  return step
}

const avg = (v: number[]): number | null => (v.length ? v.reduce((a, b) => a + b, 0) / v.length : null)

export function buildHistory(store: Store, room: RoomRow, from: number, to: number, requestedStep: number | null): History {
  const raw = to - from <= RAW_RANGE_MS
  const stepSeconds = chooseStep(from, to, requestedStep, raw)
  const stepMs = stepSeconds * 1000
  const n = Math.ceil((to - from) / stepMs)
  const buckets: Bucket[] = Array.from({ length: n }, () => ({ co2: [], temperature: [], humidity: [], count: null }))
  const indexOf = (t: number): number => Math.floor((t - from) / stepMs)
  const setCount = (b: Bucket | undefined, v: number) => {
    if (b) b.count = Math.max(b.count ?? 0, Math.max(0, v))
  }

  if (raw) {
    for (const r of store.air.between(room.id, from - 1, to - 1)) {
      const b = buckets[indexOf(r.t)]
      b?.co2.push(r.co2)
      b?.temperature.push(r.temperature)
      b?.humidity.push(r.humidity)
    }
    const snaps = store.counter.snapshotsBetween(room.id, from - COUNT_COVERS_MS, to)
    snaps.forEach((s, i) => {
      if (!s.usable) return
      const next = snaps[i + 1]
      const start = Math.max(s.t, from)
      const end = Math.min(to, next ? Math.min(next.t, s.t + COUNT_COVERS_MS) : s.t + COUNT_COVERS_MS)
      if (end <= start) return
      for (let k = Math.max(0, indexOf(start)); k <= Math.min(n - 1, indexOf(end - 1)); k++) setCount(buckets[k], s.rawCount)
    })
  } else {
    for (const m of store.minutes.range(room.id, from, to)) {
      const b = buckets[indexOf(m.t)]
      if (!b) continue
      if (m.co2 !== null) b.co2.push(m.co2)
      if (m.temperature !== null) b.temperature.push(m.temperature)
      if (m.humidity !== null) b.humidity.push(m.humidity)
      if (m.countMax !== null) setCount(b, m.countMax)
    }
  }

  const points = buckets.map((b, i) => ({
    t: new Date(from + i * stepMs).toISOString(),
    co2: round(avg(b.co2)),
    temperature: round(avg(b.temperature)),
    humidity: round(avg(b.humidity)),
    count: b.count,
  }))
  const events =
    to - from > EVENT_RANGE_MS
      ? []
      : store.events.query({ roomId: room.id, from, to, limit: MAX_POINTS, before: null, types: ['entry', 'exit'] }).reverse()
  return { from: new Date(from).toISOString(), to: new Date(to).toISOString(), stepSeconds, points, events }
}

export function buildDaily(store: Store, room: RoomRow, from: number, to: number): DailySummary[] {
  const firstDay = istDayStart(from)
  const end = istDayStart(to - 1) + DAY_MS
  const byDay = new Map(store.minutes.days(room.id, firstDay, end, room.thresholds.co2HighPpm).map((d) => [d.day, d]))
  const out: DailySummary[] = []
  for (let start = firstDay; start < end; start += DAY_MS) {
    const d = byDay.get(Math.floor((start + IST_OFFSET_MS) / DAY_MS))
    out.push({
      date: istDateString(start),
      peakCount: d?.peakCount ?? null,
      hoursOccupied: round((d?.occupiedMinutes ?? 0) / 60) ?? 0,
      hoursVacant: round((d?.vacantMinutes ?? 0) / 60) ?? 0,
      avgCo2: round(d?.avgCo2 ?? null),
      peakCo2: round(d?.peakCo2 ?? null),
      minutesHighCo2: d?.highMinutes ?? 0,
    })
  }
  return out
}

export function buildHeatmap(store: Store, room: RoomRow, from: number, to: number): (number | null)[][] {
  const sums = Array.from({ length: 7 }, () => new Array<number>(24).fill(0))
  const counts = Array.from({ length: 7 }, () => new Array<number>(24).fill(0))
  for (const h of store.minutes.hours(room.id, from, to)) {
    const t = h.bucket * HOUR_MS - IST_OFFSET_MS
    const row = istWeekday(t)
    const col = istHour(t)
    const s = sums[row]
    const c = counts[row]
    if (s && c) {
      s[col] = (s[col] ?? 0) + h.sum
      c[col] = (c[col] ?? 0) + h.n
    }
  }
  return sums.map((row, r) => row.map((sum, c) => ((counts[r]?.[c] ?? 0) > 0 ? round(sum / (counts[r]?.[c] ?? 1), 2) : null)))
}
