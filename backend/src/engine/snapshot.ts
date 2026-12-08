import type { DeviceRow } from '../db/devices.js'
import { rawCountOf } from '../db/counter.js'
import type { RoomRow } from '../db/rooms.js'
import type { Store } from '../db/store.js'
import { DAY_MS, istDayStart } from '../time/ist.js'
import type { AirPanel, Co2Band, Device, DeviceDetail, OccupancyPanel, RoomSnapshot, Thresholds } from '../types.js'
import { trendOf } from './co2.js'
import { deviceStatusOf, freshnessOf } from './status.js'

export type EmptyLevelFn = (roomId: string, now: number) => number | null

const iso = (t: number | null): string | null => (t === null ? null : new Date(t).toISOString())
const bool = (v: number | null): boolean | null => (v === null ? null : v === 1)

export function toDevice(store: Store, d: DeviceRow, roomName: string | null, t: Thresholds, now: number): Device {
  return {
    deviceId: d.deviceId,
    type: d.type,
    roomId: d.roomId,
    roomName,
    status: deviceStatusOf(d.lastSeen, bool(d.sensorReady), now, t),
    lastSeen: iso(d.lastSeen),
    uptimeMs: d.uptimeMs,
    restarts24h: store.devices.restartsSince(d.deviceId, now - DAY_MS),
    timeSynced: d.type === 'air' ? bool(d.timeSynced) : null,
    sensorReady: d.type === 'counter' ? bool(d.sensorReady) : null,
    baselineReady: d.type === 'counter' ? bool(d.baselineReady) : null,
    calibrationSuspect: d.calibrationSuspect === 1,
    firmware: d.firmware,
    rssi: d.rssi,
    restartDetection: d.type === 'counter' ? (d.uptimeMs === null ? 'weak' : 'reliable') : null,
  }
}

export function toDeviceDetail(store: Store, d: DeviceRow, room: RoomRow | undefined, now: number, defaults: Thresholds): DeviceDetail {
  const base = toDevice(store, d, room?.name ?? null, room?.thresholds ?? defaults, now)
  return { ...base, lastPayload: d.lastPayload ? (JSON.parse(d.lastPayload) as object) : null }
}

function band(co2: number, t: Thresholds): Co2Band {
  if (co2 > t.co2HighPpm) return 'high'
  return co2 >= t.co2ElevatedPpm ? 'elevated' : 'good'
}

export function buildSnapshot(store: Store, emptyLevel: EmptyLevelFn, room: RoomRow, now: number): RoomSnapshot {
  const t = room.thresholds
  const rows = store.devices.forRoom(room.id)
  const runtime = store.runtime.get(room.id)
  const counterDev = rows.find((d) => d.type === 'counter')
  const airDev = rows.find((d) => d.type === 'air')

  let occupancy: OccupancyPanel | null = null
  const counterState = counterDev && store.counter.get(counterDev.deviceId)
  if (counterDev && counterState) {
    const raw = rawCountOf(counterState)
    const totals = store.minutes.totals(room.id, istDayStart(now), now + 1)
    occupancy = {
      count: Math.max(0, raw),
      rawCount: raw,
      entriesToday: totals.entries,
      exitsToday: totals.exits,
      drifted: runtime?.drifted ?? false,
      freshness: freshnessOf(counterDev.lastSeen, now, t),
      updatedAt: new Date(counterDev.lastSeen).toISOString(),
    }
  }

  let air: AirPanel | null = null
  const reading = airDev && store.air.latest(room.id, now)
  if (airDev && reading) {
    const slope = runtime?.co2Slope ?? 0
    const level = emptyLevel(room.id, now)
    air = {
      co2Ppm: reading.co2,
      temperatureC: reading.temperature,
      humidityPct: reading.humidity,
      co2Band: band(reading.co2, t),
      co2Trend: trendOf(slope, t),
      co2Slope: Math.round(slope * 10) / 10,
      emptyLevelPpm: level === null ? null : Math.round(level),
      highSince: iso(runtime?.highSince ?? null),
      outOfRange: reading.co2 < 400 || reading.co2 > 5000,
      freshness: freshnessOf(reading.t, now, t),
      updatedAt: new Date(reading.t).toISOString(),
    }
  }

  return {
    id: room.id,
    hostel: room.hostel,
    floor: room.floor,
    name: room.name,
    capacity: room.capacity,
    state: runtime?.state ?? 'unknown',
    stateSince: new Date(runtime?.stateSince ?? now).toISOString(),
    stateReason: runtime?.reason ?? 'Waiting for the first evaluation',
    occupancy,
    air,
    activeAlerts: store.alerts.countActive(room.id),
    devices: rows.map((d) => toDevice(store, d, room.name, t, now)),
    thresholds: t,
  }
}
