import { rawCountOf } from '../db/counter.js'
import type { RoomRow } from '../db/rooms.js'
import type { Store } from '../db/store.js'
import type { Bus } from '../bus.js'
import { DAY_MS, MINUTE_MS } from '../time/ist.js'
import type { EventType, RoomEvent, RoomSnapshot } from '../types.js'
import { roomConditions, deviceConditions, type AlertCondition, type DeviceFacts } from './alertRules.js'
import { nextHighSince, percentile } from './co2.js'
import { evaluateState, type AirInput, type CounterInput } from './roomState.js'
import { buildSnapshot } from './snapshot.js'
import { deviceStatusOf } from './status.js'

const EMPTY_LEVEL_TTL_MS = 5 * MINUTE_MS
const EMPTY_LEVEL_MIN_MINUTES = 360
const EMPTY_LEVEL_PERCENTILE = 0.05

export interface EvaluateOptions {
  record?: boolean
  trigger?: 'air' | 'other'
}

export function createEngine(store: Store, bus: Bus) {
  const emptyLevelCache = new Map<string, { at: number; value: number | null }>()

  function emptyLevel(roomId: string, now: number): number | null {
    const hit = emptyLevelCache.get(roomId)
    if (hit && Math.abs(now - hit.at) < EMPTY_LEVEL_TTL_MS) return hit.value
    const samples = store.minutes.co2Samples(roomId, now - DAY_MS, now + 1)
    const value = samples.length >= EMPTY_LEVEL_MIN_MINUTES ? percentile(samples, EMPTY_LEVEL_PERCENTILE) : null
    emptyLevelCache.set(roomId, { at: now, value })
    return value
  }

  function recordEvent(roomId: string, at: number, type: EventType, detail: string): RoomEvent {
    const event = store.events.insert(roomId, at, type, detail)
    bus.emit('event', event)
    return event
  }

  function reconcileAlerts(roomId: string | null, desired: AlertCondition[], now: number): void {
    const key = (type: string, deviceId: string | null) => `${type}|${deviceId ?? ''}`
    const wanted = new Map(desired.map((c) => [key(c.type, c.deviceId), c]))
    const open = store.alerts.openForScope(roomId)
    const openKeys = new Set(open.map((a) => key(a.type, a.deviceId)))
    let changed = false
    for (const a of open) {
      if (!wanted.has(key(a.type, a.deviceId))) {
        store.alerts.close(a.id, now)
        changed = true
      }
    }
    for (const [k, c] of wanted) {
      if (openKeys.has(k)) continue
      const id = store.alerts.open({ roomId, deviceId: c.deviceId, type: c.type, message: c.message, at: now })
      if (id === null) continue
      changed = true
      if (roomId) recordEvent(roomId, now, 'alert_raised', c.message)
    }
    if (changed) bus.emit('alerts', null)
  }

  function evaluateRoom(room: RoomRow, now: number, opts: EvaluateOptions = {}): void {
    const t = room.thresholds
    const rows = store.devices.forRoom(room.id)
    const counterDev = rows.find((d) => d.type === 'counter')
    const airDev = rows.find((d) => d.type === 'air')
    const facts: DeviceFacts[] = rows.map((d) => ({
      deviceId: d.deviceId,
      type: d.type,
      status: deviceStatusOf(d.lastSeen, d.sensorReady === null ? null : d.sensorReady === 1, now, t),
      sensorReady: d.sensorReady === null ? null : d.sensorReady === 1,
      baselineReady: d.baselineReady === null ? null : d.baselineReady === 1,
      dupLastAt: d.dupLastAt,
    }))
    const statusOf = (id: string | undefined) => facts.find((f) => f.deviceId === id)?.status

    let counter: CounterInput | null = null
    const counterState = counterDev && store.counter.get(counterDev.deviceId)
    if (counterDev && counterState) {
      const status = statusOf(counterDev.deviceId)
      counter = {
        usable: (status === 'online' || status === 'stale') && counterDev.baselineReady === 1,
        rawCount: rawCountOf(counterState),
        lastCrossingAt: store.events.lastCrossing(room.id, now),
        zeroSince: store.counter.zeroSince(room.id, now),
      }
    }

    const windowMs = (Math.max(t.driftWindowMin, t.vacancyTimeoutMin, 10) + 1) * MINUTE_MS
    const readings = store.air.between(room.id, now - windowMs, now).map((r) => ({ t: r.t, co2: r.co2 }))
    const airStatus = statusOf(airDev?.deviceId)
    const air: AirInput | null =
      airDev && readings.length > 0
        ? { usable: airStatus === 'online' || airStatus === 'stale', readings, emptyLevel: emptyLevel(room.id, now) }
        : null

    const result = evaluateState({ now, thresholds: t, counter, air })
    const prev = store.runtime.get(room.id)
    const unchanged = prev && prev.state === result.state && prev.drifted === result.drifted
    const highSince = nextHighSince({
      prevHighSince: prev?.highSince ?? null,
      prevEvaluatedAt: prev?.evaluatedAt ?? null,
      now,
      readings,
      airUsable: air?.usable === true,
      highPpm: t.co2HighPpm,
      maxGapMs: t.offlineAfterSec * 1000,
    })
    store.runtime.save({
      roomId: room.id,
      state: result.state,
      stateSince: unchanged ? prev.stateSince : now,
      drifted: result.drifted,
      reason: result.reason,
      co2Slope: result.co2Slope,
      highSince,
      evaluatedAt: now,
    })

    if (opts.record) {
      store.minutes.add(room.id, now, {
        count: counter?.usable ? Math.max(0, counter.rawCount) : undefined,
        occupied: result.state === 'occupied' || result.state === 'likely_occupied',
        vacant: result.state === 'vacant' || result.state === 'likely_vacant',
      })
    }

    for (const d of rows) {
      const offline = statusOf(d.deviceId) === 'offline'
      if (offline === (d.offlineReported === 1)) continue
      store.devices.setOfflineReported(d.deviceId, offline)
      recordEvent(room.id, now, offline ? 'device_offline' : 'device_online', `${d.deviceId} ${offline ? 'went offline' : 'is back online'}`)
    }

    const conditions = roomConditions({
      now,
      capacity: room.capacity,
      co2HighPpm: t.co2HighPpm,
      devices: facts,
      drifted: result.drifted,
      rawCount: counter?.usable ? counter.rawCount : null,
      highSince,
    })
    reconcileAlerts(room.id, conditions, now)
    bus.emit('room', { roomId: room.id, trigger: opts.trigger ?? 'other' })
  }

  function evaluateRoomById(roomId: string, now: number, opts?: EvaluateOptions): void {
    const room = store.rooms.get(roomId)
    if (room) store.tx(() => evaluateRoom(room, now, opts))
  }

  function evaluateUnassigned(now: number): void {
    const conditions = store.devices.unassigned().flatMap((d) =>
      deviceConditions(
        { deviceId: d.deviceId, type: d.type, status: 'online', sensorReady: null, baselineReady: null, dupLastAt: d.dupLastAt },
        now,
      ).filter((c) => c.type === 'duplicate_device'),
    )
    store.tx(() => reconcileAlerts(null, conditions, now))
  }

  function evaluateAll(now: number, opts?: EvaluateOptions): void {
    for (const room of store.rooms.list()) store.tx(() => evaluateRoom(room, now, opts))
    evaluateUnassigned(now)
  }

  return {
    emptyLevel,
    recordEvent,
    evaluateRoom: evaluateRoomById,
    evaluateAll,
    evaluateUnassigned,
    snapshot: (room: RoomRow, now: number): RoomSnapshot => buildSnapshot(store, emptyLevel, room, now),
    snapshotById(roomId: string, now: number): RoomSnapshot | undefined {
      const room = store.rooms.get(roomId)
      return room && buildSnapshot(store, emptyLevel, room, now)
    },
  }
}
export type Engine = ReturnType<typeof createEngine>
