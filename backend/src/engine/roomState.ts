import type { RoomState, Thresholds, Trend } from '../types.js'
import { MINUTE_MS } from '../time/ist.js'
import { coversWindow, fitSlope, mean, trendOf, type Reading } from './co2.js'

export interface CounterInput {
  usable: boolean
  rawCount: number
  lastCrossingAt: number | null
  zeroSince: number | null
}

export interface AirInput {
  usable: boolean
  readings: Reading[]
  emptyLevel: number | null
}

export interface StateInput {
  now: number
  thresholds: Thresholds
  counter: CounterInput | null
  air: AirInput | null
}

export interface StateResult {
  state: RoomState
  drifted: boolean
  reason: string
  co2Slope: number
  trend: Trend
}

const FIVE_MIN_MS = 5 * MINUTE_MS

function driftEvidence(i: StateInput, counter: CounterInput, air: AirInput): boolean {
  const t = i.thresholds
  const windowMs = t.driftWindowMin * MINUTE_MS
  if (air.emptyLevel === null) return false
  if (counter.lastCrossingAt !== null && i.now - counter.lastCrossingAt < windowMs) return false
  if (!coversWindow(air.readings, i.now, windowMs, t.offlineAfterSec * 1000)) return false
  const slope = fitSlope(air.readings, i.now, windowMs)
  if (slope === null || slope >= t.co2RisePpmPer5Min) return false
  const limit = air.emptyLevel + t.driftMarginPpm
  const whole = mean(air.readings, i.now, windowMs)
  const recent = mean(air.readings, i.now, FIVE_MIN_MS)
  return whole !== null && recent !== null && whole <= limit && recent <= limit
}

function co2CalmFor(i: StateInput, air: AirInput): boolean {
  const t = i.thresholds
  const windowMs = t.vacancyTimeoutMin * MINUTE_MS
  if (!coversWindow(air.readings, i.now, windowMs, t.offlineAfterSec * 1000)) return false
  const slope = fitSlope(air.readings, i.now, windowMs)
  return slope !== null && slope < t.co2RisePpmPer5Min
}

export function evaluateState(i: StateInput): StateResult {
  const t = i.thresholds
  const counter = i.counter?.usable ? i.counter : null
  const air = i.air?.usable ? i.air : null
  if (!counter && !air) {
    return { state: 'unknown', drifted: false, reason: 'No usable data from the room sensors', co2Slope: 0, trend: 'steady' }
  }

  const slope = air ? fitSlope(air.readings, i.now, FIVE_MIN_MS) : null
  const trend = trendOf(slope, t)
  const rising = trend === 'rising'
  const base = { co2Slope: slope ?? 0, trend }
  const timeoutMs = t.vacancyTimeoutMin * MINUTE_MS
  const confirming = { state: 'likely_vacant' as const, drifted: false, reason: 'Confirming the room is empty', ...base }

  if (counter) {
    const raw = counter.rawCount
    if (raw >= 1) {
      if (air && driftEvidence(i, counter, air)) {
        return {
          state: 'likely_vacant',
          drifted: true,
          reason: `The count says ${raw} but CO2 has sat near the empty level; the count may have drifted`,
          ...base,
        }
      }
      return { state: 'occupied', drifted: false, reason: `${raw} ${raw === 1 ? 'person' : 'people'} counted inside`, ...base }
    }
    const negative = raw < 0
    const note = negative ? ' (count fell below zero, so an entry was missed)' : ''
    if (rising) {
      return { state: 'likely_occupied', drifted: negative, reason: `CO2 is rising although the door count is 0${note}`, ...base }
    }
    const zeroLongEnough = counter.zeroSince !== null && i.now - counter.zeroSince >= timeoutMs
    if (zeroLongEnough && (!air || co2CalmFor(i, air))) {
      const why = air ? 'Door count is 0 and CO2 is steady' : 'Door count has been 0'
      return { state: 'vacant', drifted: negative, reason: `${why}${note}`, ...base }
    }
    return { ...confirming, drifted: negative, reason: `${confirming.reason}${note}` }
  }

  if (!air) return confirming
  if (rising) return { state: 'likely_occupied', drifted: false, reason: 'CO2 is rising', ...base }
  if (co2CalmFor(i, air)) return { state: 'vacant', drifted: false, reason: 'CO2 has been steady or falling', ...base }
  return confirming
}
