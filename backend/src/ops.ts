import { rawCountOf, totalEntries, totalExits } from './db/counter.js'
import type { Store } from './db/store.js'
import type { Engine } from './engine/engine.js'
import { AppError } from './errors.js'

function startCountAtZero(store: Store, deviceId: string, roomId: string, now: number): number {
  const state = store.counter.get(deviceId)
  if (!state) return 0
  const before = rawCountOf(state)
  state.offset = totalEntries(state) - totalExits(state)
  state.lastSnapshotAt = now
  store.counter.save(state)
  const device = store.devices.get(deviceId)
  store.counter.insertSnapshot({
    roomId,
    deviceId,
    receivedAt: now,
    entries: state.lastEntries,
    exits: state.lastExits,
    sensorReady: device?.sensorReady !== 0,
    baselineReady: device?.baselineReady === 1,
    session: state.session,
    rawCount: 0,
  })
  return before
}

export function resetCount(store: Store, engine: Engine, roomId: string, by: string, now: number): void {
  if (!store.rooms.get(roomId)) throw new AppError(404, 'room_not_found', 'Room not found')
  const counter = store.devices.forRoom(roomId).find((d) => d.type === 'counter')
  if (!counter || !store.counter.get(counter.deviceId)) {
    throw new AppError(409, 'no_counter', 'This room has no counter that has reported yet')
  }
  store.tx(() => {
    const before = startCountAtZero(store, counter.deviceId, roomId, now)
    engine.recordEvent(roomId, now, 'count_reset', `Count reset from ${before} to 0 by ${by}`)
  })
  engine.evaluateRoom(roomId, now)
}

export function assignDevice(store: Store, engine: Engine, deviceId: string, roomId: string | null, now: number): void {
  const device = store.devices.get(deviceId)
  if (!device) throw new AppError(404, 'device_not_found', 'Device not found')
  if (roomId !== null) {
    if (!store.rooms.get(roomId)) throw new AppError(404, 'room_not_found', 'Room not found')
    const clash = store.devices.forRoom(roomId).find((d) => d.type === device.type && d.deviceId !== deviceId)
    if (clash) throw new AppError(409, 'room_has_device', `Room already has an ${device.type} device (${clash.deviceId})`)
  }
  const previous = device.roomId
  if (previous === roomId) return
  store.tx(() => {
    store.devices.setRoom(deviceId, roomId)
    store.devices.setOfflineReported(deviceId, false)
    if (roomId !== null && device.type === 'counter') startCountAtZero(store, deviceId, roomId, now)
    if (roomId === null) store.alerts.closeForDevice(deviceId, now)
  })
  if (previous) engine.evaluateRoom(previous, now)
  if (roomId) engine.evaluateRoom(roomId, now)
  engine.evaluateUnassigned(now)
}
