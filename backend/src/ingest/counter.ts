import { rawCountOf, totalEntries, totalExits, type CounterState } from '../db/counter.js'
import type { Store } from '../db/store.js'
import type { Engine } from '../engine/engine.js'
import { trendOf } from '../engine/co2.js'
import { MINUTE_MS } from '../time/ist.js'
import { DEFAULT_THRESHOLDS } from '../types.js'
import type { BootCheck } from '../engine/restart.js'
import { checkBoot } from './boot.js'
import { offlineMs, type IngestResult } from './air.js'
import { ensureDevice } from './register.js'

export interface CounterReading {
  deviceId: string
  entries: number
  exits: number
  sensorReady: boolean
  baselineReady: boolean
  /** null for polled counters, which also means restarts are only seen as a drop in the counts */
  uptimeMs: number | null
  restartNumber: number | null
  rssi: number | null
  firmware: string | null
  payload: object
}

const MAX_CROSSING_EVENTS = 20
const SNAPSHOT_EVERY_MS = MINUTE_MS

function fresh(deviceId: string): CounterState {
  return {
    deviceId,
    session: 1,
    carriedEntries: 0,
    carriedExits: 0,
    lastEntries: 0,
    lastExits: 0,
    restartNumber: null,
    offset: 0,
    lastSnapshotAt: 0,
    beforeRestart: null,
  }
}

type Saved = Pick<CounterState, 'carriedEntries' | 'carriedExits' | 'lastEntries' | 'lastExits' | 'session' | 'restartNumber'>

function saveBeforeRestart(s: CounterState): string {
  const saved: Saved = {
    carriedEntries: s.carriedEntries,
    carriedExits: s.carriedExits,
    lastEntries: s.lastEntries,
    lastExits: s.lastExits,
    session: s.session,
    restartNumber: s.restartNumber,
  }
  return JSON.stringify(saved)
}

function restoreBeforeRestart(s: CounterState): void {
  if (s.beforeRestart === null) return
  Object.assign(s, JSON.parse(s.beforeRestart) as Saved)
  s.beforeRestart = null
}

export function ingestCounter(store: Store, engine: Engine, r: CounterReading, now: number): IngestResult {
  let roomId: string | null = null
  const rejected = store.tx(() => {
    const device = ensureDevice(store, r.deviceId, 'counter', now)
    roomId = device.roomId
    const known = store.counter.get(r.deviceId)
    const state = known ?? fresh(r.deviceId)

    const dropped = known !== undefined && (r.entries < state.lastEntries || r.exits < state.lastExits)
    let restarted = dropped
    let kind: BootCheck['kind'] = 'first'
    if (r.uptimeMs !== null) {
      const check = checkBoot(store, device, now, r.uptimeMs, r.restartNumber, state.restartNumber, offlineMs(store, device.roomId))
      kind = check.kind
      if (check.kind === 'duplicate' && !check.switchBack) return true
      if (check.switchBack) {
        restoreBeforeRestart(state)
        store.devices.dropLastRestart(r.deviceId)
      }
      restarted = check.kind === 'first' ? dropped : check.restarted
      if (check.kind === 'restart') state.beforeRestart = saveBeforeRestart(state)
    }

    const beforeEntries = totalEntries(state)
    const beforeExits = totalExits(state)
    if (restarted) {
      state.carriedEntries += state.lastEntries
      state.carriedExits += state.lastExits
      state.session += 1
    }
    state.lastEntries = r.entries
    state.lastExits = r.exits
    state.restartNumber = r.restartNumber ?? state.restartNumber
    const dEntries = known ? Math.max(0, totalEntries(state) - beforeEntries) : 0
    const dExits = known ? Math.max(0, totalExits(state) - beforeExits) : 0

    const wasCalibrated = device.baselineReady === 1
    const flagsChanged =
      device.baselineReady === null ||
      wasCalibrated !== r.baselineReady ||
      (device.sensorReady === 1) !== r.sensorReady
    store.devices.recordSeen(r.deviceId, {
      lastSeen: now,
      uptimeMs: r.uptimeMs,
      rssi: r.rssi,
      firmware: r.firmware,
      timeSynced: null,
      sensorReady: r.sensorReady,
      baselineReady: r.baselineReady,
      lastPayload: JSON.stringify(r.payload),
    })
    if (restarted && kind !== 'duplicate') store.devices.addRestart(r.deviceId, now)

    const room = device.roomId
    if (room) {
      if (restarted) engine.recordEvent(room, now, 'counter_restart', `Counter restarted (session ${state.session})`)
      if (device.baselineReady === 0 && r.baselineReady) {
        engine.recordEvent(room, now, 'calibrated', 'Doorway calibration finished')
        const slope = store.runtime.get(room)?.co2Slope ?? 0
        const rising = trendOf(slope, store.rooms.get(room)?.thresholds ?? DEFAULT_THRESHOLDS) === 'rising'
        store.devices.setCalibrationSuspect(r.deviceId, rising)
      }
      for (let i = 0; i < Math.min(dEntries, MAX_CROSSING_EVENTS); i++) engine.recordEvent(room, now, 'entry', 'Person entered')
      for (let i = 0; i < Math.min(dExits, MAX_CROSSING_EVENTS); i++) engine.recordEvent(room, now, 'exit', 'Person left')
      if (dEntries > 0 || dExits > 0) store.minutes.add(room, now, { entries: dEntries, exits: dExits })

      const changed = !known || restarted || flagsChanged || dEntries > 0 || dExits > 0
      if (changed || now - state.lastSnapshotAt >= SNAPSHOT_EVERY_MS) {
        store.counter.insertSnapshot({
          roomId: room,
          deviceId: r.deviceId,
          receivedAt: now,
          entries: r.entries,
          exits: r.exits,
          sensorReady: r.sensorReady,
          baselineReady: r.baselineReady,
          session: state.session,
          rawCount: rawCountOf(state),
        })
        state.lastSnapshotAt = now
      }
    }
    store.counter.save(state)
    return false
  })
  if (roomId) engine.evaluateRoom(roomId, now)
  else engine.evaluateUnassigned(now)
  return { rejected }
}
