import type { Thresholds, Trend } from '../types.js'

export interface Reading {
  t: number
  co2: number
}

const FIVE_MIN_MS = 300_000
const MIN_SLOPE_SPAN_MS = 60_000

/** Least-squares slope in ppm per 5 min over (now - windowMs, now]; null when the data spans under 1 min. */
export function fitSlope(readings: Reading[], now: number, windowMs: number): number | null {
  const pts = readings.filter((r) => r.t > now - windowMs && r.t <= now)
  const first = pts[0]
  const last = pts[pts.length - 1]
  if (!first || !last || pts.length < 2 || last.t - first.t < MIN_SLOPE_SPAN_MS) return null
  const origin = first.t
  let sx = 0
  let sy = 0
  let sxx = 0
  let sxy = 0
  for (const p of pts) {
    const x = (p.t - origin) / 1000
    sx += x
    sy += p.co2
    sxx += x * x
    sxy += x * p.co2
  }
  const n = pts.length
  const denom = n * sxx - sx * sx
  if (denom === 0) return null
  return ((n * sxy - sx * sy) / denom) * (FIVE_MIN_MS / 1000)
}

export function trendOf(slope: number | null, t: Thresholds): Trend {
  if (slope === null) return 'steady'
  if (slope >= t.co2RisePpmPer5Min) return 'rising'
  if (slope <= -t.co2RisePpmPer5Min) return 'falling'
  return 'steady'
}

/** Readings span the whole window with no gap above maxGapMs. */
export function coversWindow(readings: Reading[], now: number, windowMs: number, maxGapMs: number): boolean {
  const pts = readings.filter((r) => r.t > now - windowMs && r.t <= now)
  const first = pts[0]
  const last = pts[pts.length - 1]
  if (!first || !last) return false
  if (first.t - (now - windowMs) > maxGapMs || now - last.t > maxGapMs) return false
  for (let i = 1; i < pts.length; i++) {
    const a = pts[i - 1]
    const b = pts[i]
    if (a && b && b.t - a.t > maxGapMs) return false
  }
  return true
}

export function mean(readings: Reading[], now: number, windowMs: number): number | null {
  const pts = readings.filter((r) => r.t > now - windowMs && r.t <= now)
  if (pts.length === 0) return null
  return pts.reduce((s, r) => s + r.co2, 0) / pts.length
}

/** p in 0..1, linear interpolation; values must be sorted ascending. */
export function percentile(sorted: number[], p: number): number | null {
  if (sorted.length === 0) return null
  const pos = (sorted.length - 1) * p
  const lo = Math.floor(pos)
  const hi = Math.ceil(pos)
  const a = sorted[lo] ?? 0
  const b = sorted[hi] ?? a
  return a + (b - a) * (pos - lo)
}

export interface HighRunInput {
  prevHighSince: number | null
  prevEvaluatedAt: number | null
  now: number
  readings: Reading[]
  airUsable: boolean
  highPpm: number
  maxGapMs: number
}

/** Start of the current continuous run above the high limit, or null. */
export function nextHighSince(i: HighRunInput): number | null {
  const latest = i.readings[i.readings.length - 1]
  if (!i.airUsable || !latest || latest.co2 <= i.highPpm) return null
  if (i.prevHighSince !== null && i.prevEvaluatedAt !== null && i.now - i.prevEvaluatedAt <= i.maxGapMs) {
    return i.prevHighSince
  }
  let since = latest.t
  for (let k = i.readings.length - 2; k >= 0; k--) {
    const r = i.readings[k]
    const next = i.readings[k + 1]
    if (!r || !next || r.co2 <= i.highPpm || next.t - r.t > i.maxGapMs) break
    since = r.t
  }
  return since
}
